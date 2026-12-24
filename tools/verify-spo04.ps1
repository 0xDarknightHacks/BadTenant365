# Live proof of SPO-04 (DisallowInfectedFileDownload). Both lab tenants were already vulnerable (false), so the earlier runs
# were no-ops and the write path never ran. Method: read the original, set the SECURE state by hand (true), deploy SPO-04,
# confirm the tenant now reads false (independent read, not the module's 5-minute cache), revert by run id (every ledger
# entry must be Reverted), confirm the secure state (true) came back, then put the ORIGINAL value back and confirm it.
# E5 LAB TENANT ONLY (tenant id checked below). Run it from the module folder as ./tools/verify-spo04.ps1, in a pwsh session
# where the module is imported and Connect-BadTenant365 -ConfigPath ./config-e5.json has connected (all workloads).
$ErrorActionPreference = 'Stop'
# The E5 lab tenant id comes from the git-ignored ./config-e5.json (run from the module folder), not from this file.
$e5Tenant = (Get-Content ./config-e5.json -Raw -ErrorAction Stop | ConvertFrom-Json).tenantId
if (-not $e5Tenant) { throw 'config-e5.json has no tenantId. Aborting.' }
$ctxTenant = (Get-MgContext).TenantId
if ($ctxTenant -ne $e5Tenant) { throw "Wrong tenant: $ctxTenant (this script is for the E5 lab tenant only)" }
$bt = Get-Module BadTenant365
if (-not $bt) { throw 'Import the BadTenant365 module first.' }
$flavor = & $bt { $script:BtSharePointFlavor }
"SharePoint flavour in this session: $flavor"
if ($flavor -ne 'PnP' -and $flavor -ne 'SPO') { throw 'SharePoint is not connected (flavour is empty). Connect all workloads first.' }

function Read-Setting {
    # Direct read, bypassing the module's 5-minute cache. Takes about a minute on a live tenant.
    $t = if ($flavor -eq 'PnP') { Get-PnPTenant -ErrorAction Stop } else { Get-SPOTenant -ErrorAction Stop }
    [bool]$t.DisallowInfectedFileDownload
}
function Write-Setting {
    param([bool] $Value)
    if ($flavor -eq 'PnP') { Set-PnPTenant -DisallowInfectedFileDownload $Value -ErrorAction Stop }
    else                   { Set-SPOTenant -DisallowInfectedFileDownload $Value -ErrorAction Stop }
}
function Wait-Until {
    # True only after 2 consecutive agreeing reads (reads lag writes).
    param([bool] $Wanted, [int] $TimeoutSec = 900)
    $deadline = (Get-Date).AddSeconds($TimeoutSec); $agree = 0
    while ((Get-Date) -lt $deadline) {
        $hit = $false
        try { $hit = ((Read-Setting) -eq $Wanted) } catch { $hit = $false }
        if ($hit) { $agree++; if ($agree -ge 2) { return $true } } else { $agree = 0 }
        Start-Sleep -Seconds 5
    }
    return $false
}

$row = [ordered]@{ Original = '-'; Seeded = '-'; Handler = '-'; Effect = '-'; Revert = '-'; Baseline = '-'; Restored = '-'; Unsafe = $false; RunId = '-' }
$orig = Read-Setting
$row.Original = $orig
"[SPO-04] original DisallowInfectedFileDownload = $orig"
try {
    if ($orig -eq $true) { $row.Seeded = 'already secure' }
    else {
        Write-Setting $true
        $row.Seeded = if (Wait-Until $true) { 'OK' } else { 'TIMEOUT' }
    }
    if ($row.Seeded -eq 'OK' -or $row.Seeded -eq 'already secure') {
        $null = New-BadTenant365Deployment -ScenarioId 'SPO-04' -Force
        $runDir = & $bt { $script:BtRunContext.RunDir }
        $runId  = Split-Path $runDir -Leaf
        $row.RunId = $runId
        $led    = Get-Content (Join-Path $runDir 'ledger.json') -Raw | ConvertFrom-Json
        $types  = @($led.entries | ForEach-Object { $_.objectType } | Sort-Object -Unique)
        $row.Handler = if ($types -contains 'SPOTenantSetting') { 'ledgered SPOTenantSetting' } else { "NOT ledgered (types: $($types -join ','))" }
        $row.Effect  = if (Wait-Until $false) { 'OK' } else { 'TIMEOUT' }
        $res = @(Remove-BadTenant365Deployment -RunId $runId -Force)
        $bad = @($res | Where-Object { $_.Status -ne 'Reverted' }).Count
        $row.Revert = "$($res.Count - $bad) of $($res.Count) Reverted"
        if ($bad -gt 0) { $row.Unsafe = $true }
        $row.Baseline = if (Wait-Until $true) { 'OK' } else { 'MISMATCH' }
    }
}
finally {
    Write-Setting $orig
    $row.Restored = if (Wait-Until $orig) { 'OK' } else { 'MISMATCH' }
}

$ok = ($row.Seeded -in 'OK', 'already secure') -and $row.Effect -eq 'OK' -and (-not $row.Unsafe) -and $row.Baseline -eq 'OK' -and $row.Restored -eq 'OK' -and $row.Handler -like 'ledgered*' -and $row.Revert -match '^(\d+) of \1 Reverted$' -and $row.Revert -notmatch '^0 of'
$status = if ($ok) { 'CLEAN' } elseif ($row.Unsafe) { 'PROBLEM-UNSAFE' } else { 'PROBLEM' }
"[SPO-04] {0}  run={1} original={2} seeded={3} handler={4} effect={5} revert={6} baseline={7} restored={8}" -f $status, $row.RunId, $row.Original, $row.Seeded, $row.Handler, $row.Effect, $row.Revert, $row.Baseline, $row.Restored
