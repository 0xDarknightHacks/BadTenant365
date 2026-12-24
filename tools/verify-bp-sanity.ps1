# BP-only regression check: for each chosen scenario do 1 baseline read, 2 live deploy, 3 independent read that the change is
# there, 4 revert by run id, 5 independent read that the setting is back at the baseline. It never touches a scenario whose
# baseline is already vulnerable (that would not be a valid test) and it stops at the first scenario that is not clean.
# Run from the module folder, in a pwsh session where the module is imported and Connect-BadTenant365 -ConfigPath ./config.json
# has connected (all workloads):    ./tools/verify-bp-sanity.ps1 -Scenario ENT-27,EXO-02,MDO-02,PUR-01
# The lab tenant id is read from the git-ignored ./config.json; the script refuses to run against the E5 tenant.
param(
    [Parameter(Mandatory)]
    [ValidateSet('ENT-27', 'EXO-02', 'MDO-02', 'PUR-01', 'SPO-01', 'TMS-02', 'ORG-02')]
    [string[]] $Scenario
)
$ErrorActionPreference = 'Stop'

$cfg = Get-Content ./config.json -Raw -ErrorAction Stop | ConvertFrom-Json
if (-not $cfg.tenantId) { throw 'config.json has no tenantId. Aborting.' }
if ((Get-MgContext).TenantId -ne $cfg.tenantId) { throw 'Not connected to the tenant named in ./config.json. Aborting.' }
if (Test-Path ./config-e5.json) {
    $e5 = Get-Content ./config-e5.json -Raw | ConvertFrom-Json
    if ($e5.tenantId -and ($e5.tenantId -eq $cfg.tenantId)) { throw 'config.json and config-e5.json name the same tenant. Aborting.' }
}
$bt = Get-Module BadTenant365
if (-not $bt) { throw 'Import the BadTenant365 module first.' }
$flavor = & $bt { $script:BtSharePointFlavor }
$mod    = & $bt { Get-BtExoModuleName }

function Format-State { param($S) (($S.Keys | Sort-Object | ForEach-Object { "$_=$($S[$_])" }) -join '; ') }

function Test-Same {
    param($A, $B)
    if ($null -eq $A -or $null -eq $B) { return $false }
    if (@($A.Keys).Count -ne @($B.Keys).Count) { return $false }
    foreach ($k in $B.Keys) { if ("$($A[$k])" -ne "$($B[$k])") { return $false } }
    return $true
}

function Wait-State {
    # True only after 2 consecutive agreeing reads (reads lag writes); polls every 5 s.
    param([scriptblock] $Get, [scriptblock] $Pred, [int] $TimeoutSec)
    $deadline = (Get-Date).AddSeconds($TimeoutSec); $agree = 0; $last = $null
    while ((Get-Date) -lt $deadline) {
        $hit = $false
        try { $last = & $Get; $hit = [bool](& $Pred $last) } catch { $hit = $false }
        if ($hit) { $agree++; if ($agree -ge 2) { return [pscustomobject]@{ Ok = $true; State = $last } } } else { $agree = 0 }
        Start-Sleep -Seconds 5
    }
    return [pscustomobject]@{ Ok = $false; State = $last }
}

$cases = @{
    'ENT-27' = @{
        Timeout = 600
        Get = {
            $r = Invoke-MgGraphRequest -Method GET -Uri '/v1.0/policies/crossTenantAccessPolicy/default' -ErrorAction Stop
            $t = $r['inboundTrust']
            @{ MfaAccepted = [string][bool]$t['isMfaAccepted']; HybridJoinedAccepted = [string][bool]$t['isHybridAzureADJoinedDeviceAccepted']; CompliantAccepted = [string][bool]$t['isCompliantDeviceAccepted'] }
        }
        Vuln = { param($s) ($s.MfaAccepted -eq 'True') -and ($s.HybridJoinedAccepted -eq 'True') -and ($s.CompliantAccepted -eq 'True') }
    }
    'EXO-02' = @{
        Timeout = 600
        Get = { $c = & "$mod\Get-OrganizationConfig" -ErrorAction Stop; @{ AuditDisabled = [string][bool]$c.AuditDisabled } }
        Vuln = { param($s) $s.AuditDisabled -eq 'True' }
    }
    'MDO-02' = @{
        Timeout = 600
        Get = {
            $c = & "$mod\Get-HostedContentFilterPolicy" -Identity Default -ErrorAction Stop
            $f = & "$mod\Get-HostedConnectionFilterPolicy" -Identity Default -ErrorAction Stop
            @{ AllowedSenderDomains = (@($c.AllowedSenderDomains | ForEach-Object { "$_" }) | Sort-Object) -join ','
               AllowedSenders       = (@($c.AllowedSenders | ForEach-Object { "$_" }) | Sort-Object) -join ','
               EnableSafeList       = [string][bool]$f.EnableSafeList
               IPAllowList          = (@($f.IPAllowList | ForEach-Object { "$_" }) | Sort-Object) -join ',' }
        }
        Vuln = { param($s) ($s.AllowedSenderDomains -match 'example\.com') -and ($s.EnableSafeList -eq 'True') -and ($s.IPAllowList -match '192\.0\.2\.10') }
    }
    'PUR-01' = @{
        Timeout = 1500
        Get = { $c = & "$mod\Get-AdminAuditLogConfig" -ErrorAction Stop; @{ UnifiedAuditLogIngestionEnabled = [string][bool]$c.UnifiedAuditLogIngestionEnabled } }
        Vuln = { param($s) $s.UnifiedAuditLogIngestionEnabled -eq 'False' }
    }
    'SPO-01' = @{
        Timeout = 1500
        Get = {
            $t = if ($flavor -eq 'PnP') { Get-PnPTenant -ErrorAction Stop } else { Get-SPOTenant -ErrorAction Stop }
            @{ DefaultLinkPermission = "$($t.DefaultLinkPermission)"; DefaultSharingLinkType = "$($t.DefaultSharingLinkType)"
               OneDriveSharingCapability = "$($t.OneDriveSharingCapability)"; PreventExternalUsersFromResharing = "$($t.PreventExternalUsersFromResharing)"
               RequireAnonymousLinksExpireInDays = "$($t.RequireAnonymousLinksExpireInDays)"; SharingCapability = "$($t.SharingCapability)"
               SharingDomainRestrictionMode = "$($t.SharingDomainRestrictionMode)" }
        }
        Vuln = { param($s) ($s.DefaultLinkPermission -eq 'Edit') -and ($s.DefaultSharingLinkType -eq 'AnonymousAccess') -and ($s.SharingCapability -eq 'ExternalUserAndGuestSharing') -and ($s.OneDriveSharingCapability -eq 'ExternalUserAndGuestSharing') }
    }
    'TMS-02' = @{
        Timeout = 600
        Get = {
            $p = Get-CsTeamsMeetingPolicy -Identity Global -ErrorAction Stop
            @{ AllowAnonymousUsersToStartMeeting = [string][bool]$p.AllowAnonymousUsersToStartMeeting; AllowPSTNUsersToBypassLobby = [string][bool]$p.AllowPSTNUsersToBypassLobby; AutoAdmittedUsers = "$($p.AutoAdmittedUsers)" }
        }
        Vuln = { param($s) ($s.AllowAnonymousUsersToStartMeeting -eq 'True') -and ($s.AllowPSTNUsersToBypassLobby -eq 'True') -and ($s.AutoAdmittedUsers -eq 'Everyone') }
    }
    'ORG-02' = @{
        Timeout = 600
        Get = {
            $g = @(Get-MgGroup -Filter "displayName eq 'BT365-public-group'" -ErrorAction Stop)
            @{ GroupsNamedBT365PublicGroup = [string]$g.Count; Visibility = $(if ($g.Count -gt 0) { "$($g[0].Visibility)" } else { '-' }) }
        }
        Vuln  = { param($s) ($s.GroupsNamedBT365PublicGroup -eq '1') -and ($s.Visibility -eq 'Public') }
        Clean = { param($s) $s.GroupsNamedBT365PublicGroup -eq '0' }
    }
}

$allClean = $true
foreach ($id in $Scenario) {
    $c = $cases[$id]
    $row = [ordered]@{ Id = $id; RunId = '-'; Deploy = '-'; Effect = '-'; Revert = '-'; Back = '-'; Note = '' }
    $runId = $null
    "[$id] ---------------------------------------------------------------"
    $before = & $c.Get
    "[$id] 1 baseline        : $(Format-State $before)"
    $notValid = [bool](& $c.Vuln $before)
    if ($c.ContainsKey('Clean') -and -not [bool](& $c.Clean $before)) { $notValid = $true }
    if ($notValid) {
        $row.Note = 'the baseline is already in the vulnerable (or a non-clean) state, so a deploy would prove nothing; nothing was written'
    }
    else {
        try {
            $null = New-BadTenant365Deployment -ScenarioId $id -Force
            $runDir = & $bt { $script:BtRunContext.RunDir }
            $runId  = Split-Path $runDir -Leaf
            $row.RunId = $runId
            $led = Get-Content (Join-Path $runDir 'ledger.json') -Raw | ConvertFrom-Json
            $n = @($led.entries).Count
            $row.Deploy = "run $runId, $n ledger entr(y/ies)"
            "[$id] 2 deployed        : $($row.Deploy)"
            if ($n -eq 0) { $row.Note = 'nothing was ledgered (the deploy was a no-op), so there is no effect to validate' }
            $eff = Wait-State -Get $c.Get -Pred $c.Vuln -TimeoutSec $c.Timeout
            $row.Effect = if ($eff.Ok) { 'OK' } else { 'TIMEOUT' }
            "[$id] 3 after deploy    : $(Format-State $eff.State)   [$($row.Effect)]"
        }
        finally {
            if ($runId) {
                $res = @(Remove-BadTenant365Deployment -RunId $runId -Force)
                $bad = @($res | Where-Object { $_.Status -ne 'Reverted' }).Count
                $row.Revert = "$($res.Count - $bad) of $($res.Count) Reverted"
                "[$id] 4 reverted        : $($row.Revert)"
            }
        }
        if ($runId) {
            $back = Wait-State -Get $c.Get -Pred { param($s) Test-Same $s $before } -TimeoutSec $c.Timeout
            $row.Back = if ($back.Ok) { 'OK' } else { 'MISMATCH' }
            "[$id] 5 after revert    : $(Format-State $back.State)   [$($row.Back)]"
        }
    }
    $revOk = ($row.Revert -match '^(\d+) of (\d+) Reverted$') -and ($Matches[1] -eq $Matches[2]) -and ([int]$Matches[2] -gt 0)
    $clean = ($row.Effect -eq 'OK') -and $revOk -and ($row.Back -eq 'OK') -and (-not $row.Note)
    $status = if ($clean) { 'CLEAN' } elseif ($notValid) { 'NOT-A-TEST' } else { 'NOT CLEAN' }
    "[$id] RESULT {0}  run={1} effect={2} revert={3} back-to-baseline={4} {5}" -f $status, $row.RunId, $row.Effect, $row.Revert, $row.Back, $row.Note
    if (-not $clean) { $allClean = $false; 'Stopping at the first scenario that is not clean. Nothing further was run.'; break }
}
''
"Overall: " + $(if ($allClean) { 'all requested scenarios CLEAN' } else { 'NOT all clean (see above)' })
