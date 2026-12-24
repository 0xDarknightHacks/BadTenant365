<#
    verify-e5.ps1 - baseline-verified live test of BadTenant365 scenarios on the E5 lab tenant, one workload per run.
    Run in the connected E5 session (fresh pwsh -NoProfile; Import-Module ./BadTenant365.psd1; Connect-BadTenant365 -ConfigPath ./config-e5.json):
        ./tools/verify-e5.ps1 -Workload Entra            (run from the module folder; optional: -Only ENT-11,ENT-12)
    Per scenario (the 5 steps):
      1 baseline  : full read-only snapshot of the workload surface, taken TWICE (keys that differ between the two are
                    volatile and ignored), after any seed objects exist
      2 deploy    : New-BadTenant365Deployment -ScenarioId X -Force
      3 effect    : polled snapshot must DIFFER from baseline (read straight from Graph/EXO/..., not from the tool's ledger)
      4 revert    : Remove-BadTenant365Deployment -RunId ... -Force (every ledger entry must say Reverted)
      5 confirm   : polled snapshot must EQUAL the baseline; then seeds are removed (by id) and the tenant must equal the pre-seed state
    Outcomes: CLEAN | NO-OP (ledger empty, nothing changed: tenant already vulnerable, NOT proven) | SKIPPED | PROBLEM (tenant verified restored)
              | PROBLEM-UNSAFE (could not verify restore: the run STOPS).  Never deletes by name; seeds are removed by the ids this script created.
    Output: console, ./BadTenant365-output-e5/verify-e5-<workload>-<stamp>.transcript.txt and .json
#>
[CmdletBinding()]
param(
    [ValidateSet('Entra','Rest')] [string]$Workload = 'Entra',   # Rest = Exchange, Defender for Office 365, Org, Purview, SharePoint, Teams (30 scenarios)
    [string[]]$Only
)
$ErrorActionPreference = 'Stop'

# The E5 lab tenant id and name come from the git-ignored ./config-e5.json (run from the module folder), not from this file.
$e5Cfg    = Get-Content ./config-e5.json -Raw -ErrorAction Stop | ConvertFrom-Json
$E5Tenant = $e5Cfg.tenantId
if (-not $E5Tenant) { throw 'config-e5.json has no tenantId. Aborting.' }
$e5Host   = ("$($e5Cfg.organization)" -split '\.')[0]
if ((Get-MgContext).TenantId -ne $E5Tenant) { throw "Not connected to the E5 lab tenant ($E5Tenant). Aborting." }
if (-not (Get-Module BadTenant365)) { throw 'Import-Module ./BadTenant365.psd1 and Connect-BadTenant365 -ConfigPath ./config-e5.json first.' }

$outRoot  = './BadTenant365-output-e5'
$runsRoot = "$outRoot/runs"
$stamp    = Get-Date -Format 'yyyyMMdd-HHmmss'
Start-Transcript -Path "$outRoot/verify-e5-$Workload-$stamp.transcript.txt" | Out-Null

# ---------------------------------------------------------------- helpers
$script:LastCondError = $null
function Wait-Stable([scriptblock]$Cond, [int]$TimeoutSec, [int]$Need = 2) {
    # NOTE: PowerShell variable names are case-insensitive and scriptblocks see the caller's scope, so the locals here
    # must never be named like variables a condition uses ($t would shadow the script's $T table). Hence the __ prefix.
    $__ok = 0; $__elapsed = 0
    while ($__elapsed -le $TimeoutSec) {
        $__res = $false
        try { $__res = [bool](& $Cond) } catch { $__res = $false; $script:LastCondError = $_.Exception.Message }
        if ($__res) { $__ok++ } else { $__ok = 0 }
        if ($__ok -ge $Need) { return $true }
        Start-Sleep 5; $__elapsed += 5
    }
    return $false
}
function ConvertTo-Canon($o) {
    if ($null -eq $o) { return $null }
    if ($o -is [System.Collections.IDictionary]) {
        $h = [ordered]@{}
        foreach ($k in ($o.Keys | Sort-Object)) { if ("$k" -match '^@odata|[mM]odifiedDateTime|lastModified|renewedDateTime') { continue }; $h["$k"] = ConvertTo-Canon $o[$k] }
        return $h
    }
    if ($o -is [System.Collections.IEnumerable] -and $o -isnot [string]) { return @($o | ForEach-Object { ConvertTo-Canon $_ }) }
    return $o
}
function Get-Hash($o) {
    $j = ConvertTo-Json (ConvertTo-Canon $o) -Depth 12 -Compress
    [BitConverter]::ToString([System.Security.Cryptography.SHA1]::HashData([Text.Encoding]::UTF8.GetBytes("$j"))).Replace('-','').Substring(0,12)
}
function Get-GraphAll([string]$Uri) {
    $items = @(); $next = $Uri
    while ($next) { $r = Invoke-MgGraphRequest -Method GET -Uri $next; $items += @($r.value); $next = $r.'@odata.nextLink' }
    $items
}
function Get-GraphOne([string]$Uri) { Invoke-MgGraphRequest -Method GET -Uri $Uri }
function Compare-Snap($A, $B, $Keys) { @($Keys | Where-Object { "$($A[$_])" -ne "$($B[$_])" }) }
function Show-Diff($A, $B, $Keys) {
    foreach ($k in @($Keys)) {
        $x = "$($A[$k])"; $y = "$($B[$k])"
        $i = 0; $m = [Math]::Min($x.Length, $y.Length)
        while ($i -lt $m -and $x[$i] -eq $y[$i]) { $i++ }
        $from = [Math]::Max(0, $i - 60)
        $xs = $x.Substring($from, [Math]::Min(180, $x.Length - $from)); $ys = $y.Substring($from, [Math]::Min(180, $y.Length - $from))
        Write-Host "    '$k' first differs at char ${i}:`n      A=[...$xs]`n      B=[...$ys]" -ForegroundColor DarkYellow
    }
}

# ---------------------------------------------------------------- Entra snapshot (read-only)
function Get-EntraSnapshot([string[]]$SnapKeys) {
    $s = [ordered]@{}
    # $SnapKeys limits the read to the surfaces a scenario can touch (empty = everything).
    $add = { param($k, [scriptblock]$f) if ($SnapKeys -and ($k -notin $SnapKeys)) { return }; try { $s[$k] = "$(& $f)" } catch { $s[$k] = "ERR: $($_.Exception.Message)" } }
    & $add 'ca'          { (Get-GraphAll '/v1.0/identity/conditionalAccess/policies' | Sort-Object id | ForEach-Object { "{0}|{1}|{2}|{3}" -f $_.id, $_.displayName, $_.state, (Get-Hash @{ c = $_.conditions; g = $_.grantControls; s = $_.sessionControls }) }) -join "`n" }
    & $add 'namedLoc'    { (Get-GraphAll '/v1.0/identity/conditionalAccess/namedLocations' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.displayName)|$(Get-Hash $_)" }) -join "`n" }
    & $add 'secDefaults' { (Get-GraphOne '/v1.0/policies/identitySecurityDefaultsEnforcementPolicy').isEnabled }
    & $add 'authzPolicy' { ConvertTo-Json (ConvertTo-Canon (Get-GraphOne '/v1.0/policies/authorizationPolicy')) -Depth 8 -Compress }
    & $add 'authzDetail' { $a = Get-GraphOne '/v1.0/policies/authorizationPolicy'; ($a.defaultUserRolePermissions | ConvertTo-Json -Compress -Depth 5) + "|invites=$($a.allowInvitesFrom)|guestRole=$($a.guestUserRoleId)" }
    # The collection endpoint returns 400 on E5; read per id, as the tool does.
    & $add 'authMethods' { ('Email','Fido2','MicrosoftAuthenticator','Sms','SoftwareOath','TemporaryAccessPass','Voice','X509Certificate' | ForEach-Object {
        $mid = $_
        try { $c = Get-GraphOne "/v1.0/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/$mid"; "$mid|$($c.state)|$(Get-Hash $c)" } catch { "$mid|unreadable" } }) -join "`n" }
    & $add 'groupSettings' { (Get-GraphAll '/v1.0/groupSettings' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.displayName)|$(Get-Hash $_)" }) -join "`n" }
    & $add 'deviceReg'   { Get-Hash (Get-GraphOne '/v1.0/policies/deviceRegistrationPolicy') }
    & $add 'consentReq'  { Get-Hash (Get-GraphOne '/v1.0/policies/adminConsentRequestPolicy') }
    & $add 'xTenant'     { Get-Hash (Get-GraphOne '/v1.0/policies/crossTenantAccessPolicy/default') }
    & $add 'timeout'     { (Get-GraphAll '/v1.0/policies/activityBasedTimeoutPolicies' | Sort-Object id | ForEach-Object { "$($_.id)|$(Get-Hash $_)" }) -join "`n" }
    & $add 'users'       { (Get-GraphAll '/v1.0/users?$select=id,userPrincipalName,accountEnabled&$top=999' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.userPrincipalName)|$($_.accountEnabled)" }) -join "`n" }
    & $add 'groups'      { (Get-GraphAll '/v1.0/groups?$select=id,displayName,groupTypes,membershipRule,securityEnabled,isAssignableToRole&$top=999' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.displayName)|$(Get-Hash $_)" }) -join "`n" }
    & $add 'apps'        { (Get-GraphAll '/v1.0/applications?$select=id,displayName,identifierUris,web,passwordCredentials,keyCredentials,requiredResourceAccess&$top=999' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.displayName)|pw=$(@($_.passwordCredentials).Count)|key=$(@($_.keyCredentials).Count)|$(Get-Hash @{ w = $_.web; r = $_.requiredResourceAccess; u = $_.identifierUris })" }) -join "`n" }
    & $add 'sps'         { (Get-GraphAll '/v1.0/servicePrincipals?$select=id,appId,displayName,accountEnabled&$top=999' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.appId)|$($_.displayName)|$($_.accountEnabled)" }) -join "`n" }
    & $add 'graphGrants' { $g = @(Get-GraphAll "/v1.0/servicePrincipals?`$filter=appId eq '00000003-0000-0000-c000-000000000000'&`$select=id")[0].id
                           (Get-GraphAll "/v1.0/servicePrincipals/$g/appRoleAssignedTo" | Sort-Object id | ForEach-Object { "$($_.id)|$($_.principalId)|$($_.appRoleId)" }) -join "`n" }
    & $add 'roleAssign'  { (Get-GraphAll '/v1.0/roleManagement/directory/roleAssignments' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.principalId)|$($_.roleDefinitionId)" }) -join "`n" }
    foreach ($r in @{ GA = '62e90394-69f5-4237-9190-012177145e10'; PRA = 'e8611ab8-c189-46e8-94e1-60213ab1f814' }.GetEnumerator()) {
        & $add "pim$($r.Key)" { $a = @((Get-GraphOne "/v1.0/policies/roleManagementPolicyAssignments?`$filter=scopeId eq '/' and scopeType eq 'DirectoryRole' and roleDefinitionId eq '$($r.Value)'&`$expand=policy(`$expand=rules)").value)[0]
                                (@($a.policy.rules) | Sort-Object id | ForEach-Object { "$($_.id)=$(Get-Hash $_)" }) -join "`n" }
    }
    & $add 'emCatalogs'  { (Get-GraphAll '/v1.0/identityGovernance/entitlementManagement/catalogs' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.displayName)" }) -join "`n" }
    & $add 'emPackages'  { (Get-GraphAll '/v1.0/identityGovernance/entitlementManagement/accessPackages' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.displayName)" }) -join "`n" }
    $s
}

# ---------------------------------------------------------------- seeds (objects a scenario needs to act on; removed by id afterwards)
function New-SeedCa([string]$Name, [hashtable]$Cond, [hashtable]$Grant, [hashtable]$Session = $null) {
    $c = @{ users = @{ includeUsers = @('None') }; applications = @{ includeApplications = @('All') }; clientAppTypes = @('all') }
    foreach ($k in $Cond.Keys) { $c[$k] = $Cond[$k] }
    $b = @{ displayName = $Name; state = 'enabled'; conditions = $c; grantControls = $Grant }
    if ($Session) { $b.sessionControls = $Session }
    $r  = Invoke-MgGraphRequest -Method POST -Uri '/v1.0/identity/conditionalAccess/policies' -Body ($b | ConvertTo-Json -Depth 8) -ContentType 'application/json'
    $id = $r.id
    $vis = Wait-Stable {
        $a = (Get-GraphOne "/v1.0/identity/conditionalAccess/policies/$id").state
        $l = ((Get-GraphOne '/v1.0/identity/conditionalAccess/policies').value | Where-Object id -eq $id).state
        ($a -eq 'enabled') -and ($l -eq 'enabled')
    } 240
    $undo = @{ Type = 'ca'; Id = $id }
    if (-not $vis) { Invoke-SeedUndo $undo; throw "seed policy $id did not become visible/enabled in time (deleted again)" }
    [pscustomobject]@{ Desc = "CA seed $id ($Name)"; Undo = $undo }
}
# Seeds carry plain data (no closures: a closure runs in a new module scope and cannot see this script's functions).
function Invoke-SeedUndo($u) {
    switch ($u.Type) {
        'ca' {
            $sid = $u.Id
            Invoke-MgGraphRequest -Method DELETE -Uri "/v1.0/identity/conditionalAccess/policies/$sid"
            if (-not (Wait-Stable { -not (@((Get-GraphOne '/v1.0/identity/conditionalAccess/policies').value) | Where-Object { $_.id -eq $sid }) } 240)) { throw "seed policy $sid still listed 240s after DELETE" }
        }
        'devreg' {
            $o = $u.Orig
            $restore = @{ userDeviceQuota = $o.userDeviceQuota; multiFactorAuthConfiguration = $o.multiFactorAuthConfiguration; azureADRegistration = $o.azureADRegistration; azureADJoin = $o.azureADJoin; localAdminPassword = $o.localAdminPassword }
            Invoke-MgGraphRequest -Method PUT -Uri '/v1.0/policies/deviceRegistrationPolicy' -Body ($restore | ConvertTo-Json -Depth 12) -ContentType 'application/json' | Out-Null
        }
        'patch' {
            Invoke-MgGraphRequest -Method PATCH -Uri $u.Uri -Body ($u.Orig | ConvertTo-Json -Depth 8) -ContentType 'application/json' | Out-Null
            $want = Get-Hash $u.Orig; $uri = $u.Uri; $tpl = $u.Template
            if (-not (Wait-Stable { (Get-Hash (Get-Subset (Get-GraphOne $uri) $tpl)) -eq $want } 240)) { throw "settings at $uri did not return to their original values within 240s" }
        }
        default { throw "unknown seed undo type '$($u.Type)'" }
    }
}
function Get-Subset($Obj, $Template) {
    $sub = @{}
    foreach ($k in $Template.Keys) {
        if ($Template[$k] -is [System.Collections.IDictionary]) { $sub[$k] = Get-Subset $Obj[$k] $Template[$k] } else { $sub[$k] = $Obj[$k] }
    }
    $sub
}
function New-SeedPatch([string]$Uri, [hashtable]$Strict, [string]$Desc) {
    $orig = Get-Subset (Get-GraphOne $Uri) $Strict
    Invoke-MgGraphRequest -Method PATCH -Uri $Uri -Body ($Strict | ConvertTo-Json -Depth 8) -ContentType 'application/json' | Out-Null
    $want = Get-Hash $Strict
    $u = @{ Type = 'patch'; Uri = $Uri; Orig = $orig; Template = $Strict }
    if (-not (Wait-Stable { (Get-Hash (Get-Subset (Get-GraphOne $Uri) $Strict)) -eq $want } 240)) { Invoke-SeedUndo $u; throw "strict seed on $Uri was not visible within 240s (original values restored)" }
    [pscustomobject]@{ Desc = "$Desc (original values saved, restored after)"; Undo = $u }
}
function New-SeedDeviceRegStrict {
    $orig = Get-GraphOne '/v1.0/policies/deviceRegistrationPolicy'
    $o = ConvertTo-Json $orig -Depth 12 | ConvertFrom-Json -AsHashtable
    $strict = ConvertTo-Json $orig -Depth 12 | ConvertFrom-Json -AsHashtable
    $body = @{ userDeviceQuota = $strict.userDeviceQuota; multiFactorAuthConfiguration = 'required'; azureADRegistration = $strict.azureADRegistration; azureADJoin = $strict.azureADJoin; localAdminPassword = @{ isEnabled = $true } }
    $body.azureADJoin.localAdmins = @{ registeringUsers = @{ '@odata.type' = '#microsoft.graph.noDeviceRegistrationMembership' }; enableGlobalAdmins = $true }
    ConvertTo-Json $orig -Depth 12 | Set-Content "$outRoot/ent15-original.json"
    Invoke-MgGraphRequest -Method PUT -Uri '/v1.0/policies/deviceRegistrationPolicy' -Body ($body | ConvertTo-Json -Depth 12) -ContentType 'application/json' | Out-Null
    $undo = @{ Type = 'devreg'; Orig = $o }
    $null = Wait-Stable { (Get-GraphOne '/v1.0/policies/deviceRegistrationPolicy').multiFactorAuthConfiguration -eq 'required' } 240
    [pscustomobject]@{ Desc = 'device registration policy set strict (original saved to ent15-original.json)'; Undo = $undo }
}

# ---------------------------------------------------------------- scenario tables
$tables = @{}
$tables['Entra'] = @{
    Snap = { Get-EntraSnapshot -SnapKeys $script:CurKeys }
    List = @(
        @{ Id = 'ENT-01'; Seed = { New-SeedCa 'BT365-seed-ent01' @{ clientAppTypes = @('exchangeActiveSync','other') } @{ operator = 'OR'; builtInControls = @('block') } } }
        @{ Id = 'ENT-02'; Seed = { New-SeedCa 'BT365-seed-ent02' @{ applications = @{ includeApplications = @('797f4846-ba00-4fd7-ba43-dac1f8f63013') } } @{ operator = 'OR'; builtInControls = @('mfa') } } }
        @{ Id = 'ENT-03'; Seed = { New-SeedCa 'BT365-seed-ent03' @{ users = @{ includeGuestsOrExternalUsers = @{ guestOrExternalUserTypes = 'b2bCollaborationGuest'; externalTenants = @{ '@odata.type' = '#microsoft.graph.conditionalAccessAllExternalTenants'; membershipKind = 'all' } } } } @{ operator = 'OR'; builtInControls = @('mfa') } } }
        @{ Id = 'ENT-04'; Seed = { New-SeedCa 'BT365-seed-ent04' @{} @{ operator = 'OR'; authenticationStrength = @{ id = '00000000-0000-0000-0000-000000000004' } } } }
        @{ Id = 'ENT-05'; Seed = { New-SeedCa 'BT365-seed-ent05' @{} @{ operator = 'OR'; builtInControls = @('compliantDevice') } } }
        @{ Id = 'ENT-06'; Seed = { New-SeedCa 'BT365-seed-ent06' @{} @{ operator = 'OR'; builtInControls = @('mfa') } @{ signInFrequency = @{ isEnabled = $true; type = 'hours'; value = 4; frequencyInterval = 'timeBased'; authenticationType = 'primaryAndSecondaryAuthentication' } } } }
        @{ Id = 'ENT-07'; Seed = { New-SeedCa 'BT365-seed-ent07' @{ signInRiskLevels = @('high') } @{ operator = 'OR'; builtInControls = @('mfa') } } }
        @{ Id = 'ENT-08'; Seed = { New-SeedCa 'BT365-seed-ent08' @{ authenticationFlows = @{ transferMethods = 'deviceCodeFlow' } } @{ operator = 'OR'; builtInControls = @('block') } } }
        @{ Id = 'ENT-09'; Seed = { New-SeedCa 'BT365-seed-ent09' @{ locations = @{ includeLocations = @('AllTrusted') } } @{ operator = 'OR'; builtInControls = @('mfa') } } }
        @{ Id = 'ENT-10A' }; @{ Id = 'ENT-10B' }; @{ Id = 'ENT-10D' }; @{ Id = 'ENT-10E' }
        @{ Id = 'ENT-11'; Seed = { New-SeedPatch '/v1.0/policies/authorizationPolicy' @{ defaultUserRolePermissions = @{ allowedToCreateApps = $false; allowedToCreateTenants = $false } } 'authorizationPolicy: app/tenant creation restricted' } }
        @{ Id = 'ENT-12'; Seed = { New-SeedPatch '/v1.0/policies/authorizationPolicy' @{ defaultUserRolePermissions = @{ allowedToCreateSecurityGroups = $false } } 'authorizationPolicy: security group creation restricted' } }
        @{ Id = 'ENT-14'; Seed = { New-SeedPatch '/v1.0/policies/authorizationPolicy' @{ allowInvitesFrom = 'adminsAndGuestInviters'; guestUserRoleId = '2af84b1e-32c8-42b7-82bc-daa82404023b'; allowEmailVerifiedUsersToJoinOrganization = $false; allowedToSignUpEmailBasedSubscriptions = $false } 'authorizationPolicy: guest/sign-up restricted' } }
        @{ Id = 'ENT-15'; Seed = { New-SeedDeviceRegStrict } }
        @{ Id = 'ENT-16' }; @{ Id = 'ENT-17' }; @{ Id = 'ENT-18' }; @{ Id = 'ENT-19' }; @{ Id = 'ENT-20' }
        @{ Id = 'ENT-22' }; @{ Id = 'ENT-23' }
        @{ Id = 'ENT-25A' }; @{ Id = 'ENT-25B' }; @{ Id = 'ENT-25C' }
        @{ Id = 'ENT-27' }; @{ Id = 'ENT-28' }
    )
}
# ---------------------------------------------------------------- Exchange / MDO / Org / Purview / SharePoint / Teams snapshot (read-only)
# Exchange and Compliance export the same cmdlet names (the PUR-01 / EXO-08 / MDO-09 bug class), so every EXO/SCC read is module-qualified.
function Get-ExoMod { & (Get-Module BadTenant365) { Get-BtExoModuleName } }
function Get-SccMod {
    $cn = @(Get-ConnectionInformation | Where-Object { $_.State -eq 'Connected' -and $_.ConnectionUri -match 'compliance' })
    if ($cn.Count -eq 0) { throw 'no connected Security & Compliance session' }
    $cn[0].ModuleName
}
$script:VolatileProp = '^(WhenChanged|WhenCreated|WhenChangedUTC|WhenCreatedUTC|ExchangeVersion|ObjectState|RunspaceId|PSComputerName|PSShowComputerName|ObjectCategory|OrganizationId|OriginatingServer|IsValid|Guid|ExchangeObjectId|DistinguishedName|Id|ImmutableId|ObjectGuid|LastModifiedTime|CreatedTime|WhenSoftDeleted|SerializationData|Identity|DirectoryObjectVersion|ObjectVersion)$'   # *Version = Exchange write counters: they rise on every write and can never revert
function Join-Sorted($x) { (@($x) | Where-Object { $_ } | ForEach-Object { "$_" } | Sort-Object) -join ',' }
function Get-Sig($o) {
    # Stable one-line signature of an object: every property except the volatile ones above, arrays sorted.
    if ($null -eq $o) { return '' }
    $h = [ordered]@{}
    foreach ($p in ($o.PSObject.Properties | Sort-Object Name)) {
        if ($p.Name -match $script:VolatileProp) { continue }
        $v = try { $p.Value } catch { '?' }
        $h[$p.Name] = if ($null -eq $v) { '' } elseif ($v -is [System.Collections.IEnumerable] -and $v -isnot [string]) { (@($v) | ForEach-Object { "$_" } | Sort-Object) -join ';' } else { "$v" }
    }
    ConvertTo-Json $h -Compress -Depth 3
}
function Get-SigList($Items, [string]$NameProp = 'Name') {
    (@($Items) | Where-Object { $_ } | Sort-Object { "$($_.$NameProp)" } | ForEach-Object { "$($_.$NameProp)|$(Get-Sig $_)" }) -join "`n"
}
function Get-OtherSnapshot([string[]]$SnapKeys) {
    $snap = [ordered]@{}
    # $SnapKeys limits the read to the surfaces a scenario can touch (empty = everything).
    $add = { param($k, [scriptblock]$fn) if ($SnapKeys -and ($k -notin $SnapKeys)) { return }; try { $snap[$k] = "$(& $fn)" } catch { $snap[$k] = "ERR: $($_.Exception.Message)" } }
    # --- Exchange Online (module-qualified)
    & $add 'orgCfg'        { $xm = Get-ExoMod; Get-Sig (& "$xm\Get-OrganizationConfig") }
    & $add 'hostedOut'     { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-HostedOutboundSpamFilterPolicy") }
    & $add 'remoteDomain'  { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-RemoteDomain") }
    & $add 'transportRule' { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-TransportRule") }
    & $add 'extInOutlook'  { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-ExternalInOutlook") }
    & $add 'transportCfg'  { $xm = Get-ExoMod; Get-Sig (& "$xm\Get-TransportConfig") }
    & $add 'sharing'       { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-SharingPolicy") }
    & $add 'owaPolicy'     { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-OwaMailboxPolicy") }
    & $add 'mbxPerm'       { $xm = Get-ExoMod
                             $gen = @(& "$xm\Get-User" -ResultSize Unlimited | Where-Object { "$($_.RecipientTypeDetails)" -eq 'UserMailbox' -and $_.UserPrincipalName -match '^[a-z]+\.[a-z]+\d+@' } | Sort-Object UserPrincipalName)
                             ($gen | ForEach-Object { $mu = $_.UserPrincipalName
                                 @(& "$xm\Get-MailboxPermission" -Identity $mu -ErrorAction Stop | Where-Object { -not $_.IsInherited -and "$($_.User)" -notmatch 'NT AUTHORITY' } |
                                     ForEach-Object { "$mu|$($_.User)|$(@($_.AccessRights) -join '+')|$($_.Deny)" } | Sort-Object) }) -join "`n" }
    # --- Defender for Office 365 (module-qualified)
    & $add 'hcf'           { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-HostedContentFilterPolicy") }
    & $add 'conn'          { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-HostedConnectionFilterPolicy") }
    & $add 'malware'       { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-MalwareFilterPolicy") }
    & $add 'antiPhish'     { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-AntiPhishPolicy") }
    & $add 'safeLinks'     { $xm = Get-ExoMod; (Get-SigList (& "$xm\Get-SafeLinksPolicy")) + "`n--rules--`n" + (Get-SigList (& "$xm\Get-SafeLinksRule")) }
    & $add 'safeAtt'       { $xm = Get-ExoMod; (Get-SigList (& "$xm\Get-SafeAttachmentPolicy")) + "`n--rules--`n" + (Get-SigList (& "$xm\Get-SafeAttachmentRule")) }
    & $add 'atp'           { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-AtpPolicyForO365") }
    & $add 'reportSub'     { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-ReportSubmissionPolicy") }
    & $add 'teamsProt'     { $xm = Get-ExoMod; Get-SigList (& "$xm\Get-TeamsProtectionPolicy") }
    & $add 'csMsg'         { Get-Sig (Get-CsTeamsMessagingPolicy -Identity Global) }
    # --- Organisation (Graph)
    & $add 'groupsVis'     { (Get-GraphAll '/v1.0/groups?$select=id,displayName,visibility&$top=999' | Sort-Object id | ForEach-Object { "$($_.id)|$($_.displayName)|$($_.visibility)" }) -join "`n" }
    # --- Purview
    & $add 'audit'         { $xm = Get-ExoMod; "audit=$((& "$xm\Get-AdminAuditLogConfig").UnifiedAuditLogIngestionEnabled)" }
    & $add 'dlp'           { $sm = Get-SccMod; (@(& "$sm\Get-DlpCompliancePolicy") | Sort-Object Name | ForEach-Object { "$($_.Name)|$($_.Mode)|$($_.Enabled)" }) -join "`n" }
    & $add 'labels'        { $sm = Get-SccMod; (@(& "$sm\Get-Label") | Sort-Object Name | ForEach-Object { "$($_.Name)|$($_.DisplayName)|$($_.Disabled)" }) -join "`n" }
    # --- SharePoint
    & $add 'spo'           { $tn = & (Get-Module BadTenant365) { Get-BtSpoTenant }
                             $names = 'SharingCapability','OneDriveSharingCapability','DefaultSharingLinkType','DefaultLinkPermission','RequireAnonymousLinksExpireInDays','ExternalUserExpirationRequired','EmailAttestationRequired','LegacyAuthProtocolsEnabled','EnableAzureADB2BIntegration','DisallowInfectedFileDownload','RequireAcceptingAccountMatchInvitedAccount','PreventExternalUsersFromResharing','SharingDomainRestrictionMode'
                             ($names | ForEach-Object { $pn = $_; $pv = try { "$($tn.$pn)" } catch { '?' }; "$pn=$pv" }) -join ';' }
    & $add 'spoSites'      { $us = @(Get-GraphAll '/v1.0/users?$select=userPrincipalName,department&$top=999' | Where-Object { $_.userPrincipalName -match '^[a-z]+\.[a-z]+\d+@' -and $_.department })
                             $by = @($us | Group-Object { $_.department } | Sort-Object Name | Select-Object -First 3)
                             ($by | ForEach-Object {
                                 $slug = ($_.Name -replace '[^A-Za-z0-9]', '').ToLower()
                                 $url  = "https://$e5Host.sharepoint.com/sites/bt365-$slug"
                                 $site = & (Get-Module BadTenant365) { param($su) Get-BtSpoSite -Url $su } $url
                                 "$url|$(if ($site) { 'exists' } else { 'absent' })" }) -join "`n" }
    # --- Teams
    & $add 'tmsFed'        { $fc = Get-CsTenantFederationConfiguration
                             "fed=$($fc.AllowFederatedUsers);consumer=$($fc.AllowTeamsConsumer);inbound=$($fc.AllowTeamsConsumerInbound);trial=$($fc.ExternalAccessWithTrialTenants);allowed=$("$($fc.AllowedDomains)");blocked=$(Join-Sorted ($fc.BlockedDomains | ForEach-Object { $_.Domain }))" }
    & $add 'tmsMeet'       { Get-Sig (Get-CsTeamsMeetingPolicy -Identity Global) }
    & $add 'tmsClient'     { Get-Sig (Get-CsTeamsClientConfiguration -Identity Global) }
    $snap
}

# Prerequisite checks for the two scenarios that need the generated company. Return $null when fine, else the reason (-> SKIPPED).
function Test-Exo08Prereq {
    $xm = Get-ExoMod
    $mb = @(& "$xm\Get-User" -ResultSize Unlimited | Where-Object { "$($_.RecipientTypeDetails)" -eq 'UserMailbox' -and $_.UserPrincipalName -match '^[a-z]+\.[a-z]+\d+@' } | Sort-Object UserPrincipalName)
    $cj = @($mb | Where-Object { "$($_.Title)" -match 'Chief|VP|Director|Finance|HR' })
    $ot = @($mb | Where-Object { "$($_.Title)" -notmatch 'Chief|VP|Director|Finance|HR' })
    if ($cj.Count -eq 0 -or $ot.Count -eq 0) { return "needs one crown-jewel and one other generated mailbox; found $($mb.Count): $(($mb | ForEach-Object { "$($_.UserPrincipalName) [$($_.Title)]" }) -join '; ')" }
    $null
}
function Test-Spo05Prereq {
    $us = @(Get-GraphAll '/v1.0/users?$select=userPrincipalName,department&$top=999' | Where-Object { $_.userPrincipalName -match '^[a-z]+\.[a-z]+\d+@' -and $_.department })
    $nd = @($us | Group-Object { $_.department }).Count
    if ($nd -lt 2) { return "needs generated users in at least 2 departments; found $nd" }
    $null
}

$tables['Rest'] = @{
    Snap = { Get-OtherSnapshot -SnapKeys $script:CurKeys }
    List = @(
        @{ Id = 'EXO-01'; Timeout = 420 }; @{ Id = 'EXO-02'; Timeout = 420 }; @{ Id = 'EXO-03'; Timeout = 420 }; @{ Id = 'EXO-04'; Timeout = 420 }
        @{ Id = 'EXO-05'; Timeout = 420 }; @{ Id = 'EXO-06'; Timeout = 420 }; @{ Id = 'EXO-07'; Timeout = 420 }
        @{ Id = 'EXO-08'; Timeout = 420; Pre = { Test-Exo08Prereq } }
        @{ Id = 'MDO-01'; Timeout = 420 }; @{ Id = 'MDO-02'; Timeout = 420 }; @{ Id = 'MDO-03'; Timeout = 420 }; @{ Id = 'MDO-04'; Timeout = 420 }
        @{ Id = 'MDO-05'; Timeout = 420 }; @{ Id = 'MDO-06'; Timeout = 420 }; @{ Id = 'MDO-07'; Timeout = 420 }; @{ Id = 'MDO-08'; Timeout = 420 }
        @{ Id = 'MDO-10'; Timeout = 420 }
        @{ Id = 'ORG-02'; Timeout = 240 }
        @{ Id = 'PUR-01'; Timeout = 420 }; @{ Id = 'PUR-02'; Timeout = 420 }; @{ Id = 'PUR-03'; Timeout = 420 }
        @{ Id = 'SPO-01'; Timeout = 300 }; @{ Id = 'SPO-02'; Timeout = 300 }; @{ Id = 'SPO-03'; Timeout = 300 }; @{ Id = 'SPO-04'; Timeout = 300 }
        @{ Id = 'SPO-05'; Timeout = 420; Pre = { Test-Spo05Prereq } }
        @{ Id = 'TMS-01'; Timeout = 420 }; @{ Id = 'TMS-02'; Timeout = 420 }; @{ Id = 'TMS-03'; Timeout = 420 }; @{ Id = 'TMS-04'; Timeout = 420 }
    )
}
if (-not $tables.ContainsKey($Workload)) { Stop-Transcript | Out-Null; throw "Workload '$Workload' is not defined in this script yet." }
$T = $tables[$Workload]
# Surfaces each scenario can touch (keys of the snapshot). A scenario without an entry reads everything.
$keyMap = @{
    'ENT-01' = 'ca','secDefaults'; 'ENT-02' = 'ca','secDefaults'; 'ENT-03' = 'ca','secDefaults'
    'ENT-04' = 'ca'; 'ENT-05' = 'ca'; 'ENT-06' = 'ca'; 'ENT-07' = 'ca'; 'ENT-08' = 'ca'; 'ENT-09' = 'ca'
    'ENT-10A' = 'ca'; 'ENT-10B' = 'ca'; 'ENT-10D' = 'ca'; 'ENT-10E' = 'ca','groups'
    'ENT-11' = 'authzPolicy'; 'ENT-12' = 'authzPolicy','groupSettings'; 'ENT-14' = 'authzPolicy'
    'ENT-15' = 'deviceReg'; 'ENT-16' = 'authMethods'; 'ENT-17' = 'authMethods'; 'ENT-18' = 'groupSettings'
    'ENT-19' = 'users','roleAssign'; 'ENT-20' = 'pimGA','pimPRA'
    'ENT-22' = 'apps'; 'ENT-23' = 'apps','sps','graphGrants'; 'ENT-28' = 'apps'
    'ENT-25A' = 'groups','emCatalogs'; 'ENT-25B' = 'groups','emCatalogs','users'; 'ENT-25C' = 'groups'
    'ENT-27' = 'xTenant'
    'EXO-01' = 'hostedOut','remoteDomain'; 'EXO-02' = 'orgCfg'; 'EXO-03' = 'transportRule'; 'EXO-04' = 'extInOutlook'
    'EXO-05' = 'orgCfg','transportCfg'; 'EXO-06' = 'sharing'; 'EXO-07' = 'orgCfg','owaPolicy'; 'EXO-08' = 'mbxPerm'
    'MDO-01' = 'hcf'; 'MDO-02' = 'hcf','conn'; 'MDO-03' = 'hostedOut'; 'MDO-04' = 'malware'; 'MDO-05' = 'antiPhish'
    'MDO-06' = 'safeLinks'; 'MDO-07' = 'safeAtt','atp'; 'MDO-08' = 'atp'; 'MDO-10' = 'csMsg','reportSub','teamsProt'
    'ORG-02' = 'groupsVis'; 'PUR-01' = 'audit'; 'PUR-02' = 'dlp'; 'PUR-03' = 'labels'
    'SPO-01' = 'spo'; 'SPO-02' = 'spo'; 'SPO-03' = 'spo'; 'SPO-04' = 'spo'; 'SPO-05' = 'spoSites'
    'TMS-01' = 'tmsFed'; 'TMS-02' = 'tmsMeet'; 'TMS-03' = 'tmsMeet'; 'TMS-04' = 'tmsClient'
}

# ---------------------------------------------------------------- engine
function Test-Scenario($S) {
    $id = $S.Id
    $out = [ordered]@{ Id = $id; Status = ''; Detail = ''; Run = '' }
    $run = $null; $reverted = $false; $safe = $true; $seeds = @()
    $script:Unverified = $false   # set when every ledger entry says Reverted but the snapshot still differs: flagged UNVERIFIED, run continues
    try {
        $script:CurKeys = $keyMap[$id]
        $effT = if ($S.Timeout) { [int]$S.Timeout } else { 240 }
        if ($S.Pre) {
            $why = & $S.Pre
            if ($why) { $out.Status = 'SKIPPED'; $out.Detail = "$why"; return [pscustomobject]$out }
        }
        $pre = & $T.Snap
        if ($S.Seed) {
            $seeds = @(& $S.Seed)
            Write-Host "[$id] seeded   : $(($seeds | ForEach-Object { $_.Desc }) -join '; ')" -ForegroundColor DarkCyan
        }
        # Settle: re-read until two consecutive full snapshots agree (replicas can briefly disagree); max 5 tries.
        $b1 = & $T.Snap; $b2 = $null
        for ($i = 0; $i -lt 5; $i++) {
            Start-Sleep 4; $b2 = & $T.Snap
            if ((Compare-Snap $b1 $b2 @($b1.Keys)).Count -eq 0) { break }
            $b1 = $b2
        }
        $keys = @($b1.Keys | Where-Object { "$($b1[$_])" -eq "$($b2[$_])" })
        $vol  = @($b1.Keys | Where-Object { $_ -notin $keys })
        $errs = @($keys | Where-Object { "$($b1[$_])" -like 'ERR:*' })
        Write-Host "[$id] baseline : $($keys.Count) stable keys$(if ($vol) { "; STILL VOLATILE after settling (ignored): $($vol -join ', ')" })$(if ($errs) { "; UNREADABLE: $($errs -join ', ')" })" -ForegroundColor Cyan
        foreach ($v in $vol) { Write-Host "    volatile '$v': A=[$(("$($b1[$v])").Substring(0, [Math]::Min(160, "$($b1[$v])".Length)))] B=[$(("$($b2[$v])").Substring(0, [Math]::Min(160, "$($b2[$v])".Length)))]" -ForegroundColor DarkYellow }
        $base = $b1

        $dep = @(New-BadTenant365Deployment -ScenarioId $id -Force)
        $run = (Get-ChildItem $runsRoot -Directory | Sort-Object Name -Descending | Select-Object -First 1).Name
        $out.Run = $run
        if ($dep.Count -ne 1 -or $dep[0].Status -ne 'Deployed') { throw "deploy status was: $(($dep | Out-String).Trim())" }
        $led = Get-Content "$runsRoot/$run/ledger.json" -Raw | ConvertFrom-Json
        $entries = @($led.entries)
        $n = $entries.Count
        if ($n -eq 0) {
            $reverted = $true
            $out.Status = 'NO-OP'; $out.Detail = 'deployed but the ledger is empty (nothing changed; tenant already in the vulnerable state); not proven'
            return [pscustomobject]$out
        }
        $types = ($entries | ForEach-Object { "$($_.objectType)/$($_.action)" }) -join ', '
        $seen = Wait-Stable { (Compare-Snap (& $T.Snap) $base $keys).Count -gt 0 } $effT
        if (-not $seen) { throw "no change visible in the independent snapshot within ${effT}s (ledger says: $types)$(if ($script:LastCondError) { "; last condition error: $script:LastCondError" })" }
        $diff = Compare-Snap (& $T.Snap) $base $keys
        Write-Host "[$id] effect   : snapshot differs in [$($diff -join ', ')]; ledger: $types" -ForegroundColor Yellow

        $res = @(Remove-BadTenant365Deployment -RunId $run -Force)
        $reverted = $true
        $bad = @($res | Where-Object { $_.Status -ne 'Reverted' })
        if ($res.Count -ne $n -or $bad.Count -gt 0) { $safe = $false; throw "revert: expected $n Reverted, got: $(($res | Out-String).Trim())" }
        $back = Wait-Stable { (Compare-Snap (& $T.Snap) $base $keys).Count -eq 0 } ($effT + 60)
        if (-not $back) { $script:Unverified = $true; Show-Diff $base (& $T.Snap) (Compare-Snap (& $T.Snap) $base $keys); throw "not back to baseline within $($effT + 60)s; still differs in [$((Compare-Snap (& $T.Snap) $base $keys) -join ', ')]$(if ($script:LastCondError) { "; last condition error: $script:LastCondError" })" }
        Write-Host "[$id] reverted : snapshot equals baseline" -ForegroundColor Green
        $out.Status = 'CLEAN'; $out.Detail = "ledger: $types; effect seen in [$($diff -join ', ')]; reverted; back to baseline"
    }
    catch { $out.Status = 'PROBLEM'; $out.Detail = $_.Exception.Message }
    finally {
        if ($run -and -not $reverted) {
            try {
                $r2 = @(Remove-BadTenant365Deployment -RunId $run -Force)
                Write-Host "[$id] cleanup revert of $run attempted: $((@($r2 | ForEach-Object { $_.Status })) -join ',')" -ForegroundColor Yellow
                if (@($r2 | Where-Object { $_.Status -ne 'Reverted' }).Count) { $safe = $false }
            } catch { $safe = $false; Write-Host "[$id] cleanup revert FAILED for $run : $($_.Exception.Message)" -ForegroundColor Red }
        }
        foreach ($sd in @($seeds)) {
            try { Invoke-SeedUndo $sd.Undo; Write-Host "[$id] seed removed: $($sd.Desc)" -ForegroundColor DarkCyan }
            catch { $safe = $false; Write-Host "[$id] seed removal FAILED ($($sd.Desc)): $($_.Exception.Message)" -ForegroundColor Red }
        }
        if ($seeds.Count -gt 0 -and $pre) {
            $pk = @($pre.Keys | Where-Object { "$($pre[$_])" -notlike 'ERR:*' -and ($keys -contains $_) })
            if ($pk.Count -gt 0 -and -not (Wait-Stable { (Compare-Snap (& $T.Snap) $pre $pk).Count -eq 0 } 120)) {
                $safe = $false
                $now = & $T.Snap
                Write-Host "[$id] WARNING: tenant does not equal the PRE-SEED state after seed removal; differs in [$((Compare-Snap $now $pre $pk) -join ', ')]" -ForegroundColor Red
                Show-Diff $pre $now (Compare-Snap $now $pre $pk)
                $out.Detail = "$($out.Detail) [WARNING: pre-seed state not matched]"
            }
        }
    }
    if ($out.Status -eq 'PROBLEM' -and -not $safe) { $out.Status = 'PROBLEM-UNSAFE' }
    elseif ($out.Status -eq 'PROBLEM' -and $script:Unverified) { $out.Status = 'UNVERIFIED' }
    return [pscustomobject]$out
}

$results = @()
foreach ($s in $T.List) {
    if ($Only -and $s.Id -notin $Only) { continue }
    Write-Host "`n=== $($s.Id) ===" -ForegroundColor White
    $r = @(Test-Scenario $s)[-1]
    $results += $r
    $color = switch ($r.Status) { 'CLEAN' { 'Green' } 'PROBLEM' { 'Red' } 'PROBLEM-UNSAFE' { 'Red' } default { 'Yellow' } }
    Write-Host ("[{0}] {1} - {2}" -f $r.Id, $r.Status, $r.Detail) -ForegroundColor $color
    if ($r.Status -eq 'PROBLEM-UNSAFE') { Write-Host 'STOPPING: could not verify the tenant was restored. Nothing further was run.' -ForegroundColor Red; break }
}
Write-Host "`n=== SUMMARY ($Workload) ==="
$results | Format-Table Id, Status, Run, Detail -AutoSize -Wrap
$results | ConvertTo-Json | Set-Content "$outRoot/verify-e5-$Workload-$stamp.json"
Stop-Transcript | Out-Null
