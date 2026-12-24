# Live proof of the three revert handlers that never ran live because their scenarios were already vulnerable:
#   ExternalInOutlook (EXO-04), OwaMailboxPolicy (EXO-07, OWA half), CsTeamsClientConfiguration (TMS-04).
# Method per scenario: save the original state, set the SECURE state by hand, deploy the scenario, confirm the vulnerable
# state with an independent read, revert by run id (every ledger entry must be Reverted), confirm the secure state again,
# then put the ORIGINAL state back and confirm it. E5 LAB TENANT ONLY (tenant id checked below).
# Run it from the module folder as ./tools/verify-handlers.ps1, in a pwsh session where the module is imported and
# Connect-BadTenant365 -ConfigPath ./config-e5.json has connected (all workloads).
$ErrorActionPreference = 'Stop'
# The E5 lab tenant id comes from the git-ignored ./config-e5.json (run from the module folder), not from this file.
$e5Tenant = (Get-Content ./config-e5.json -Raw -ErrorAction Stop | ConvertFrom-Json).tenantId
if (-not $e5Tenant) { throw 'config-e5.json has no tenantId. Aborting.' }
$ctxTenant = (Get-MgContext).TenantId
if ($ctxTenant -ne $e5Tenant) { throw "Wrong tenant: $ctxTenant (this script is for the E5 lab tenant only)" }
$bt = Get-Module BadTenant365
if (-not $bt) { throw 'Import the BadTenant365 module first.' }

function Wait-Until {
    # True only after 2 consecutive agreeing reads (reads lag writes); polls every 5 s.
    param([scriptblock] $Test, [int] $TimeoutSec = 300)
    $deadline = (Get-Date).AddSeconds($TimeoutSec); $agree = 0
    while ((Get-Date) -lt $deadline) {
        $hit = $false
        try { $hit = [bool](& $Test) } catch { $hit = $false }
        if ($hit) { $agree++; if ($agree -ge 2) { return $true } } else { $agree = 0 }
        Start-Sleep -Seconds 5
    }
    return $false
}

function Test-StateMatch {
    param($Actual, $Wanted)
    foreach ($k in $Wanted.Keys) { if ("$($Actual[$k])" -ne "$($Wanted[$k])") { return $false } }
    return $true
}

function Invoke-Case {
    param([string] $Id, [string] $HandlerType, [scriptblock] $Get, [scriptblock] $Set, [scriptblock] $SecureFn, [scriptblock] $VulnFn)
    $row = [ordered]@{ Id = $Id; Seeded = '-'; Effect = '-'; Revert = '-'; Baseline = '-'; Restored = '-'; Handler = '-'; Unsafe = $false }
    $orig = & $Get
    "[$Id] original state: " + (($orig.Keys | Sort-Object | ForEach-Object { "$_=$($orig[$_])" }) -join '; ')
    $secure = & $SecureFn $orig
    $vuln   = & $VulnFn $orig
    try {
        if (Test-StateMatch $orig $secure) { $row.Seeded = 'already secure' }
        else {
            & $Set $secure
            $row.Seeded = if (Wait-Until { Test-StateMatch (& $Get) $secure }) { 'OK' } else { 'TIMEOUT' }
        }
        if ($row.Seeded -eq 'OK' -or $row.Seeded -eq 'already secure') {
            $null = New-BadTenant365Deployment -ScenarioId $Id -Force
            $runDir = & $bt { $script:BtRunContext.RunDir }
            $runId  = Split-Path $runDir -Leaf
            $led    = Get-Content (Join-Path $runDir 'ledger.json') -Raw | ConvertFrom-Json
            $types  = @($led.entries | ForEach-Object { $_.objectType } | Sort-Object -Unique)
            $row.Handler = if ($types -contains $HandlerType) { "ledgered $HandlerType" } else { "NOT ledgered (types: $($types -join ','))" }
            $row.Effect  = if (Wait-Until { Test-StateMatch (& $Get) $vuln }) { 'OK' } else { 'TIMEOUT' }
            $res = @(Remove-BadTenant365Deployment -RunId $runId -Force)
            $bad = @($res | Where-Object { $_.Status -ne 'Reverted' }).Count
            $row.Revert = "$($res.Count - $bad) of $($res.Count) Reverted"
            if ($bad -gt 0) { $row.Unsafe = $true }
            $row.Baseline = if (Wait-Until { Test-StateMatch (& $Get) $secure }) { 'OK' } else { 'MISMATCH' }
        }
    }
    finally {
        & $Set $orig
        $row.Restored = if (Wait-Until { Test-StateMatch (& $Get) $orig }) { 'OK' } else { 'MISMATCH' }
    }
    return $row
}

$cases = @(
    @{
        Id = 'EXO-04'; Type = 'ExternalInOutlook'
        Get = { $x = @(Get-ExternalInOutlook -ErrorAction Stop) | Select-Object -First 1; @{ Enabled = [bool]$x.Enabled } }
        Set = { param($s) Set-ExternalInOutlook -Enabled ([bool]$s.Enabled) -ErrorAction Stop }
        Secure = { param($o) @{ Enabled = $true } }
        Vuln   = { param($o) @{ Enabled = $false } }
    },
    @{
        Id = 'EXO-07'; Type = 'OwaMailboxPolicy'
        Get = {
            $o = Get-OwaMailboxPolicy -Identity 'OwaMailboxPolicy-Default' -ErrorAction Stop
            $g = Get-OrganizationConfig -ErrorAction Stop
            @{ AdditionalStorageProvidersAvailable = [bool]$o.AdditionalStorageProvidersAvailable
               PersonalAccountCalendarsEnabled     = [bool]$o.PersonalAccountCalendarsEnabled
               MailTipsAllTipsEnabled              = [bool]$g.MailTipsAllTipsEnabled
               MailTipsExternalRecipientsTipsEnabled = [bool]$g.MailTipsExternalRecipientsTipsEnabled
               BookingsEnabled                     = [bool]$g.BookingsEnabled }
        }
        Set = { param($s) Set-OwaMailboxPolicy -Identity 'OwaMailboxPolicy-Default' -AdditionalStorageProvidersAvailable ([bool]$s.AdditionalStorageProvidersAvailable) -PersonalAccountCalendarsEnabled ([bool]$s.PersonalAccountCalendarsEnabled) -ErrorAction Stop }
        # Secure = OWA off AND the organization-config values exactly as they were (they must come back after the revert).
        Secure = { param($o) @{ AdditionalStorageProvidersAvailable = $false; PersonalAccountCalendarsEnabled = $false
                                MailTipsAllTipsEnabled = $o.MailTipsAllTipsEnabled; MailTipsExternalRecipientsTipsEnabled = $o.MailTipsExternalRecipientsTipsEnabled; BookingsEnabled = $o.BookingsEnabled } }
        Vuln   = { param($o) @{ AdditionalStorageProvidersAvailable = $true; PersonalAccountCalendarsEnabled = $true } }
    },
    @{
        Id = 'TMS-04'; Type = 'CsTeamsClientConfiguration'
        Get = {
            $c = Get-CsTeamsClientConfiguration -Identity Global -ErrorAction Stop
            $h = @{}
            foreach ($n in 'AllowEmailIntoChannel', 'AllowDropBox', 'AllowBox', 'AllowGoogleDrive', 'AllowShareFile', 'AllowEgnyte') {
                if ($c.PSObject.Properties.Name -contains $n) { $h[$n] = [bool]$c.$n }
            }
            $h
        }
        Set = { param($s) $p = @{}; foreach ($k in $s.Keys) { $p[$k] = [bool]$s[$k] }; Set-CsTeamsClientConfiguration -Identity Global @p -ErrorAction Stop }
        Secure = { param($o) $h = @{}; foreach ($k in $o.Keys) { $h[$k] = $false }; $h }
        Vuln   = { param($o) $h = @{}; foreach ($k in $o.Keys) { $h[$k] = $true }; $h }
    }
)

$summary = @()
foreach ($c in $cases) {
    try { $row = Invoke-Case -Id $c.Id -HandlerType $c.Type -Get $c.Get -Set $c.Set -SecureFn $c.Secure -VulnFn $c.Vuln }
    catch { "[$($c.Id)] ERROR: $_  (original state was restored in the finally block; stopping)"; break }
    $ok = ($row.Seeded -in 'OK', 'already secure') -and $row.Effect -eq 'OK' -and (-not $row.Unsafe) -and $row.Baseline -eq 'OK' -and $row.Restored -eq 'OK' -and $row.Handler -like 'ledgered*'
    $status = if ($ok) { 'CLEAN' } elseif ($row.Unsafe) { 'PROBLEM-UNSAFE' } else { 'PROBLEM' }
    "[{0}] {1}  seeded={2} effect={3} revert={4} baseline={5} restored={6} handler={7}" -f $row.Id, $status, $row.Seeded, $row.Effect, $row.Revert, $row.Baseline, $row.Restored, $row.Handler
    $summary += $status
    if ($status -eq 'PROBLEM-UNSAFE') { 'Stopping: a revert did not report Reverted.'; break }
}
''
"Result: " + ($summary -join ', ')
