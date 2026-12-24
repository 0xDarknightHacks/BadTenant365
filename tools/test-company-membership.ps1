<#
    test-company-membership.ps1 - live regression test for New-BadTenant365Company group handling, E5 LAB TENANT ONLY.
    Run from the module folder in a pwsh session where the module is imported and connected:
        Import-Module ./BadTenant365.psd1 -Force
        Connect-BadTenant365 -ConfigPath ./config-e5.json -Workload Graph
        ./tools/test-company-membership.ps1                 (optional: -Seeds 4311,4312 -UserCount 4)

    What it does, per run: provision a small company, read back (Graph, independent of the tool's ledger) that every created user
    is a member of some group, count failed adds / ERROR log lines / mail-enabled-skip warnings / membership retries, revert the run
    by run id (every ledger entry must say Reverted), then confirm each ledgered user and group id is gone. No delete by name, no purge.
    Without -Seeds it scans seeds from 4311 upward and keeps the first six whose departments collide with an existing mail-enabled
    or dynamic group (the situation the fix is for). Seeds that were used before are avoided on purpose: their users sit in the
    recycle bin after a revert (names reserved), which would make the generator skip them.
    PASS = 0 failed adds and 0 ERROR lines in every run, every user in a group, every revert complete, nothing left behind,
    and at least one mail-enabled skip actually happened (otherwise the fix was not exercised).
#>
[CmdletBinding()]
param(
    [int[]] $Seeds,
    [int]   $UserCount = 4,
    [int]   $StartSeed = 4311     # first seed the scan tries; raise it if earlier seeds were used (their users sit in the recycle bin)
)
$ErrorActionPreference = 'Stop'
# The E5 lab tenant id comes from the git-ignored ./config-e5.json (run from the module folder), not from this file.
$e5Tenant = (Get-Content ./config-e5.json -Raw -ErrorAction Stop | ConvertFrom-Json).tenantId
if (-not $e5Tenant) { throw 'config-e5.json has no tenantId. Aborting.' }
if ((Get-MgContext).TenantId -ne $e5Tenant) { throw "Not connected to the E5 lab tenant ($e5Tenant). Aborting." }
$bt = Get-Module BadTenant365
if (-not $bt) { throw 'Import-Module ./BadTenant365.psd1 and Connect-BadTenant365 -ConfigPath ./config-e5.json first.' }

# Existing groups Graph cannot add members to (mail-enabled security / distribution list / dynamic).
$unwritable = @{}
foreach ($g in @(Get-MgGroup -All -ErrorAction Stop)) {
    $t = @($g.GroupTypes)
    if (($t -contains 'DynamicMembership') -or (-not ($t -contains 'Unified') -and $g.MailEnabled)) { $unwritable[$g.DisplayName] = $true }
}
"Existing groups Graph cannot add members to: $((@($unwritable.Keys) | Sort-Object) -join '; ')"

if (-not $Seeds) {
    $Seeds = @()
    for ($s = $StartSeed; $s -le ($StartSeed + 289) -and $Seeds.Count -lt 6; $s++) {
        $prof = New-BadTenant365Company -UserCount $UserCount -Seed $s 6>$null
        if (@($prof.groups | Where-Object { $unwritable.ContainsKey($_.DisplayName) }).Count -gt 0) { $Seeds += $s }
    }
    if ($Seeds.Count -lt 6) { throw "Only found $($Seeds.Count) seeds that collide with an unwritable group; pass -Seeds explicitly." }
}
"Seeds under test: $($Seeds -join ', ')"
''

$rows = @()
foreach ($seed in $Seeds) {
    $row = [ordered]@{ Seed = $seed; Run = ''; Users = 0; SkippedUsers = 0; NewGroups = 0; Skips = 0; AddFailures = 0; ErrorLines = 0; Retries = 0
                       InGroupFirst = -1; InGroupFinal = -1; Revert = ''; Leftover = -1; Pass = $false; Note = '' }
    $runId = $null; $reverted = $false; $nEntries = 0
    try {
        $null = New-BadTenant365Company -UserCount $UserCount -Seed $seed -Provision
        $runDir = & $bt { $script:BtRunContext.RunDir }
        $runId  = Split-Path $runDir -Leaf
        $row.Run = $runId
        $led  = Get-Content (Join-Path $runDir 'ledger.json') -Raw | ConvertFrom-Json
        $uids = @($led.entries | Where-Object { $_.objectType -eq 'EntraUser'  } | ForEach-Object { $_.objectId })
        $gids = @($led.entries | Where-Object { $_.objectType -eq 'EntraGroup' } | ForEach-Object { $_.objectId })
        $nEntries = @($led.entries).Count
        $row.Users = $uids.Count; $row.NewGroups = $gids.Count
        $logPath = Join-Path $runDir 'run.log'
        $txt = if (Test-Path $logPath) { Get-Content $logPath -Raw } else { '' }
        $row.Skips       = [regex]::Matches($txt, 'mail-enabled or dynamic').Count
        $row.AddFailures = [regex]::Matches($txt, 'Adding .* failed').Count
        $row.ErrorLines  = [regex]::Matches($txt, '\[ERROR\]').Count
        $row.Retries     = [regex]::Matches($txt, 'not ready yet').Count
        # Users the generator skipped on purpose (name held by a recycle-bin user or an existing user) are not a failure of the group handling.
        $row.SkippedUsers = [regex]::Matches($txt, 'is in the Entra recycle bin|already exists - skipped').Count

        # Independent read: every created user must belong to some group; poll up to 90 s (reads lag writes).
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while ($true) {
            $n = 0
            foreach ($id in $uids) { if (@(Get-MgUserMemberOf -UserId $id -All).Count -ge 1) { $n++ } }
            if ($row.InGroupFirst -lt 0) { $row.InGroupFirst = $n }
            $row.InGroupFinal = $n
            if ($n -ge $uids.Count -or $sw.Elapsed.TotalSeconds -gt 90) { break }
            Start-Sleep -Seconds 5
        }
    }
    catch { $row.Note = "ERROR: $(("$_" -split "`n")[0])" }
    finally {
        if ($runId) {
            try {
                $res = @(Remove-BadTenant365Deployment -RunId $runId -Force)
                $bad = @($res | Where-Object { $_.Status -ne 'Reverted' }).Count
                $row.Revert = "$($res.Count - $bad) of $nEntries Reverted"
                $reverted = ($bad -eq 0 -and $res.Count -eq $nEntries)
            }
            catch { $row.Revert = "REVERT FAILED: $(("$_" -split "`n")[0])" }
            # Leftover check by id (never by name): ledgered users and groups must be gone.
            try {
                $led2 = Get-Content (Join-Path $runDir 'ledger.json') -Raw | ConvertFrom-Json
                $left = 0
                foreach ($e in @($led2.entries | Where-Object { $_.action -eq 'Created' })) {
                    $gone = $false
                    for ($k = 0; $k -lt 12 -and -not $gone; $k++) {
                        $o = if ($e.objectType -eq 'EntraUser') { Get-MgUser -UserId $e.objectId -ErrorAction SilentlyContinue } else { Get-MgGroup -GroupId $e.objectId -ErrorAction SilentlyContinue }
                        if ($o) { Start-Sleep -Seconds 5 } else { $gone = $true }
                    }
                    if (-not $gone) { $left++ }
                }
                $row.Leftover = $left
            }
            catch { $row.Note = "$($row.Note) leftover check failed: $(("$_" -split "`n")[0])" }
        }
    }
    $row.Pass = ($row.AddFailures -eq 0) -and ($row.ErrorLines -eq 0) -and (($row.Users + $row.SkippedUsers) -eq $UserCount) -and ($row.InGroupFinal -eq $row.Users) -and $reverted -and ($row.Leftover -eq 0) -and (-not $row.Note)
    $o = [pscustomobject]$row
    $rows += $o
    ("Seed {0} run {1}: users={2} (+{14} skipped) newGroups={3} mailEnabledSkips={4} addFailures={5} errorLines={6} retries={7} inGroup first={8} final={9} revert=[{10}] leftover={11} => {12} {13}" -f `
        $o.Seed, $o.Run, $o.Users, $o.NewGroups, $o.Skips, $o.AddFailures, $o.ErrorLines, $o.Retries, $o.InGroupFirst, $o.InGroupFinal, $o.Revert, $o.Leftover, $(if ($o.Pass) { 'PASS' } else { 'FAIL' }), $o.Note, $o.SkippedUsers)
}
''
$totFail  = ($rows | Measure-Object AddFailures -Sum).Sum
$totSkip  = ($rows | Measure-Object Skips -Sum).Sum
$nPass    = @($rows | Where-Object Pass).Count
"TOTAL: runs=$($rows.Count) passed=$nPass failedAdds=$totFail mailEnabledSkips=$totSkip"
if ($nPass -eq $rows.Count -and $totSkip -gt 0) { 'RESULT: PASS (0 failed adds, the mail-enabled skip path was exercised)' }
elseif ($nPass -eq $rows.Count) { 'RESULT: INCONCLUSIVE (no run met a mail-enabled group, so the fix was not exercised)' }
else { 'RESULT: FAIL (see the FAIL lines above)' }
