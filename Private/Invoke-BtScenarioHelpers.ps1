# Shared helpers for scenario implementations. See _implementation/00_reference/PATTERN.md.
# Keep this file free of tenant-specific logic: it only compares values, records prior state,
# honours WhatIf and writes ledger entries.

function ConvertTo-BtPlainValue {
    # Normalises a value to JSON-friendly plain types: enums -> string, collections -> object[],
    # dictionaries -> hashtable. Arrays are returned wrapped so single/empty arrays survive.
    [CmdletBinding()]
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [string] -or $Value -is [bool] -or $Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal]) { return $Value }
    if ($Value -is [System.Collections.IDictionary]) {
        $h = @{}
        foreach ($k in $Value.Keys) { $h["$k"] = ConvertTo-BtPlainValue $Value[$k] }
        return $h
    }
    if ($Value -is [System.Collections.IEnumerable]) {
        $list = [System.Collections.Generic.List[object]]::new()
        foreach ($i in $Value) { $list.Add((ConvertTo-BtPlainValue $i)) }
        return , $list.ToArray()
    }
    return "$Value"
}

function Get-BtMember {
    # Reads a property from an object or a key from a dictionary; $null when absent.
    [CmdletBinding()]
    param($InputObject, [string] $Name)
    if ($null -eq $InputObject) { return $null }
    if ($InputObject -is [System.Collections.IDictionary]) {
        if ($InputObject.Contains($Name)) { return $InputObject[$Name] }
        return $null
    }
    return $InputObject.$Name
}

function Test-BtSameValue {
    # True when $Current already satisfies $Desired. Scalars compare case-insensitively as strings,
    # arrays compare as unordered sets, a dictionary Desired is a subset match against Current.
    [CmdletBinding()]
    param($Current, $Desired)
    if ($Desired -is [System.Collections.IDictionary]) {
        foreach ($k in $Desired.Keys) {
            if (-not (Test-BtSameValue (Get-BtMember $Current "$k") $Desired[$k])) { return $false }
        }
        return $true
    }
    $x = ConvertTo-BtPlainValue $Current
    $y = ConvertTo-BtPlainValue $Desired
    if (($x -is [string]) -and ($x -eq '')) { $x = $null }
    if (($y -is [string]) -and ($y -eq '')) { $y = $null }
    if (($x -is [array]) -or ($y -is [array])) {
        $xs = @(@($x) | Where-Object { $null -ne $_ } | ForEach-Object { "$_".ToLowerInvariant() } | Sort-Object)
        $ys = @(@($y) | Where-Object { $null -ne $_ } | ForEach-Object { "$_".ToLowerInvariant() } | Sort-Object)
        return (($xs -join '|') -eq ($ys -join '|'))
    }
    if (($null -eq $x) -and ($null -eq $y)) { return $true }
    if (($null -eq $x) -or ($null -eq $y)) { return $false }
    return ("$x" -ieq "$y")
}

function Get-BtPriorSubset {
    # The part of $Current that corresponds to the shape of $Desired (what a revert must restore).
    [CmdletBinding()]
    param($Current, $Desired)
    if ($Desired -is [System.Collections.IDictionary]) {
        $h = @{}
        foreach ($k in $Desired.Keys) { $h["$k"] = Get-BtPriorSubset (Get-BtMember $Current "$k") $Desired[$k] }
        return $h
    }
    return (ConvertTo-BtPlainValue $Current)
}

function Invoke-BtSettingChange {
    <#
    .SYNOPSIS
        Core "set these properties on one existing object" loop: compare, WhatIf, capture prior state,
        write, ledger. Only properties that differ are written and ledgered.
    .PARAMETER Write
        Scriptblock { param($c) ... } invoked with a hashtable of the changed properties only.
        For Exchange/Teams cmdlets splat it: Set-Thing -Identity X @c -ErrorAction Stop
        (so Desired keys must be the real cmdlet parameter names).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [string] $ObjectType,
        [Parameter(Mandatory)] [string] $ObjectId,
        [Parameter(Mandatory)] $Current,
        [Parameter(Mandatory)] [hashtable] $Desired,
        [Parameter(Mandatory)] [scriptblock] $Write,
        [string] $Label
    )

    if (-not $Label) { $Label = "$ObjectType '$ObjectId'" }
    $changes = @{}
    $prior   = @{}
    foreach ($k in $Desired.Keys) {
        $cur = Get-BtMember $Current "$k"
        if (-not (Test-BtSameValue $cur $Desired[$k])) {
            $changes["$k"] = $Desired[$k]
            $prior["$k"]   = Get-BtPriorSubset $cur $Desired[$k]
        }
    }

    if ($changes.Count -eq 0) {
        Write-BtLog "[$ScenarioId] $Label already in the vulnerable state - nothing to change." 'INFO'
        return
    }

    $parts = foreach ($k in ($changes.Keys | Sort-Object)) {
        $k + '=' + (ConvertTo-Json -InputObject $changes[$k] -Compress -Depth 6)
    }
    $desc = $parts -join ', '

    if ($Context.WhatIf) {
        Write-BtLog "[$ScenarioId] WhatIf: would set $Label : $desc" 'INFO'
        return
    }

    & $Write $changes
    Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Modified -ObjectType $ObjectType -ObjectId $ObjectId `
        -PriorState $prior -Detail "$Label : $desc" | Out-Null
    Write-BtLog "[$ScenarioId] $Label : $desc" 'OK'
}

function Invoke-BtGraphJson {
    # Thin Invoke-MgGraphRequest wrapper: JSON body in, hashtable out. Path may be '/v1.0/...' or absolute.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [ValidateSet('GET', 'PATCH', 'POST', 'PUT', 'DELETE')] [string] $Method,
        [Parameter(Mandatory)] [string] $Uri,
        $Body
    )
    if ($Uri -notmatch '^https://') { $Uri = 'https://graph.microsoft.com' + $Uri }
    $p = @{ Method = $Method; Uri = $Uri; ErrorAction = 'Stop' }
    if ($null -ne $Body) {
        $p['Body']        = ConvertTo-Json -InputObject $Body -Depth 12 -Compress
        $p['ContentType'] = 'application/json'
    }
    Invoke-MgGraphRequest @p
}

function Set-BtGraphSetting {
    <#
    .SYNOPSIS
        GET a Graph singleton, PATCH only the properties that differ, ledger as GraphResource/Modified.
        ObjectId is the Uri, so revert is a PATCH of PriorState to the same Uri.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [string] $Uri,
        [Parameter(Mandatory)] [hashtable] $Desired,
        [string] $Label
    )
    $current = Invoke-BtGraphJson -Method GET -Uri $Uri
    # No GetNewClosure(): it can lose access to module-private functions. $Uri is visible through
    # PowerShell's dynamic scoping when Invoke-BtSettingChange runs this block.
    $write = { param($c) Invoke-BtGraphJson -Method PATCH -Uri $Uri -Body $c | Out-Null }
    Invoke-BtSettingChange -Context $Context -ScenarioId $ScenarioId -ObjectType GraphResource -ObjectId $Uri `
        -Current $current -Desired $Desired -Write $write -Label $Label
}

function New-BtRandomPassword {
    # CSPRNG password with all four character classes. Never logged or ledgered by callers.
    [CmdletBinding()]
    param([int] $Length = 24)
    $sets = @('ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnopqrstuvwxyz', '23456789', '!@#$%^&*-_=+')
    $chars = [System.Collections.Generic.List[char]]::new()
    foreach ($s in $sets) { $chars.Add($s[[System.Security.Cryptography.RandomNumberGenerator]::GetInt32($s.Length)]) }
    $all = -join $sets
    while ($chars.Count -lt $Length) { $chars.Add($all[[System.Security.Cryptography.RandomNumberGenerator]::GetInt32($all.Length)]) }
    -join ($chars | Sort-Object { [System.Security.Cryptography.RandomNumberGenerator]::GetInt32(1000000) })
}

function Set-BtDirectorySetting {
    <#
    .SYNOPSIS
        Sets name/value pairs on a tenant directory setting (/groupSettings) found by displayName.
        Existing setting -> PATCH the values array (ledger GraphResource/Modified with the ORIGINAL values).
        No such setting  -> POST a new one from -TemplateId (ledger GraphResource/Created; revert DELETEs it).
        Desired values are strings (e.g. 'false', '50').
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [string] $DisplayName,
        [Parameter(Mandatory)] [string] $TemplateId,
        [Parameter(Mandatory)] [hashtable] $Desired
    )
    $all = Invoke-BtGraphJson -Method GET -Uri '/v1.0/groupSettings'
    $s   = @($all.value | Where-Object { $_.displayName -eq $DisplayName }) | Select-Object -First 1

    if ($s) {
        $original = @(@($s.values) | ForEach-Object { @{ name = $_.name; value = "$($_.value)" } })
        $curMap = @{}
        foreach ($v in $original) { $curMap[$v.name] = $v.value }
        $diff = @($Desired.Keys | Where-Object { -not (Test-BtSameValue $curMap["$_"] $Desired["$_"]) })
        if ($diff.Count -eq 0) {
            Write-BtLog "[$ScenarioId] directory setting '$DisplayName' already in the vulnerable state - nothing to change." 'INFO'
            return
        }
        $desc = ($diff | Sort-Object | ForEach-Object { "$_=$($Desired[$_])" }) -join ', '
        if ($Context.WhatIf) { Write-BtLog "[$ScenarioId] WhatIf: would set '$DisplayName' : $desc" 'INFO'; return }
        $newVals = @($original | Where-Object { $diff -notcontains $_.name } | ForEach-Object { @{ name = $_.name; value = $_.value } })
        foreach ($k in $diff) { $newVals += @{ name = $k; value = "$($Desired[$k])" } }
        $uri = "/v1.0/groupSettings/$($s.id)"
        Invoke-BtGraphJson -Method PATCH -Uri $uri -Body @{ values = $newVals } | Out-Null
        Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Modified -ObjectType GraphResource -ObjectId $uri `
            -PriorState @{ values = $original } -Detail "'$DisplayName' : $desc" | Out-Null
        Write-BtLog "[$ScenarioId] '$DisplayName' : $desc" 'OK'
        return
    }

    $desc = ($Desired.Keys | Sort-Object | ForEach-Object { "$_=$($Desired[$_])" }) -join ', '
    if ($Context.WhatIf) { Write-BtLog "[$ScenarioId] WhatIf: would create directory setting '$DisplayName' : $desc" 'INFO'; return }
    $vals = @($Desired.Keys | ForEach-Object { @{ name = $_; value = "$($Desired[$_])" } })
    $created = Invoke-BtGraphJson -Method POST -Uri '/v1.0/groupSettings' -Body @{ templateId = $TemplateId; values = $vals }
    Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Created -ObjectType GraphResource -ObjectId "/v1.0/groupSettings/$($created.id)" `
        -Detail "created '$DisplayName' : $desc" | Out-Null
    Write-BtLog "[$ScenarioId] created directory setting '$DisplayName' : $desc" 'OK'
}

function Get-BtPresentProps {
    <#
    .SYNOPSIS
        Filters a desired-settings hashtable down to the properties the live object actually exposes
        (tenants differ by licence / rollout); logs an INFO line for each one skipped.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Current,
        [Parameter(Mandatory)] [hashtable] $Want,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [string] $Label = 'object'
    )
    $out   = @{}
    $names = @($Current.PSObject.Properties.Name)
    foreach ($k in $Want.Keys) {
        if ($names -contains $k) { $out[$k] = $Want[$k] }
        else { Write-BtLog "[$ScenarioId] $Label does not expose '$k' - skipped." 'INFO' }
    }
    $out
}

function Get-BtAcceptedDomainNames {
    # Names of all accepted domains (for recipient-domain scoped Defender rules).
    [CmdletBinding()]
    param()
    @(Get-AcceptedDomain -ErrorAction Stop | ForEach-Object { "$($_.DomainName)" })
}

function Invoke-BtGraphRetry {
    <#
    .SYNOPSIS
        Runs a scriptblock, retrying only the "object not replicated yet" errors Graph returns for a few seconds
        after an app/service principal is created (404 Request_ResourceNotFound, 400 NoBackingApplicationObject).
        Any other error is raised at once. Live runs showed these lags on ENT-22, ENT-23 and ENT-28.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [scriptblock] $Script,
        [int] $MaxAttempts = 8
    )
    for ($i = 1; $i -le $MaxAttempts; $i++) {
        try { return (& $Script) }
        catch {
            if ($i -eq $MaxAttempts -or "$_" -notmatch 'Request_ResourceNotFound|NoBackingApplicationObject|PrincipalNotFound|does not exist') { throw }
            Start-Sleep -Seconds (3 * $i)
        }
    }
}

function New-BtLabApp {
    <#
    .SYNOPSIS
        Creates a harmless single-tenant app registration for a scenario (no permissions, no secret),
        ledgered AppRegistration/Created (ObjectId = application object id; revert deletes it).
        Returns the created app, or $null when it already exists or under WhatIf (callers must stop then).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [string] $DisplayName,
        [hashtable] $Body = @{}
    )
    $existing = Invoke-BtGraphJson -Method GET -Uri ("/v1.0/applications?`$filter=displayName eq '$DisplayName'&`$select=id,appId")
    if (@($existing.value).Count -gt 0) {
        Write-BtLog "[$ScenarioId] app '$DisplayName' already exists - skipped." 'INFO'
        return $null
    }
    if ($Context.WhatIf) {
        Write-BtLog "[$ScenarioId] WhatIf: would create app registration '$DisplayName'." 'INFO'
        return $null
    }
    $full = @{ displayName = $DisplayName; signInAudience = 'AzureADMyOrg' }
    foreach ($k in $Body.Keys) { $full[$k] = $Body[$k] }
    $app = Invoke-BtGraphJson -Method POST -Uri '/v1.0/applications' -Body $full
    Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Created -ObjectType AppRegistration -ObjectId $app.id `
        -Detail "app registration '$DisplayName'" | Out-Null
    Write-BtLog "[$ScenarioId] created app registration '$DisplayName'." 'OK'
    $app
}

function Get-BtAuthMethodODataType {
    # PATCH on an authenticationMethodConfiguration requires its @odata.type.
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string] $Id)
    $map = @{
        Sms                    = '#microsoft.graph.smsAuthenticationMethodConfiguration'
        Voice                  = '#microsoft.graph.voiceAuthenticationMethodConfiguration'
        Email                  = '#microsoft.graph.emailAuthenticationMethodConfiguration'
        Fido2                  = '#microsoft.graph.fido2AuthenticationMethodConfiguration'
        TemporaryAccessPass    = '#microsoft.graph.temporaryAccessPassAuthenticationMethodConfiguration'
        MicrosoftAuthenticator = '#microsoft.graph.microsoftAuthenticatorAuthenticationMethodConfiguration'
        SoftwareOath           = '#microsoft.graph.softwareOathAuthenticationMethodConfiguration'
        X509Certificate        = '#microsoft.graph.x509CertificateAuthenticationMethodConfiguration'
    }
    $map[$Id]
}

function Disable-BtCaPolicies {
    <#
    .SYNOPSIS
        Disables every ENABLED Conditional Access policy for which -Match returns true ($_ = SDK policy).
        Each one is ledgered ConditionalAccessPolicy/Modified with its prior state.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [scriptblock] $Match,
        [Parameter(Mandatory)] [string] $Reason
    )
    Import-Module Microsoft.Graph.Identity.SignIns -ErrorAction Stop
    $policies = @(Get-MgIdentityConditionalAccessPolicy -All -ErrorAction Stop)
    $hits = @($policies | Where-Object { $_.State -eq 'enabled' } | Where-Object -FilterScript $Match)
    if ($hits.Count -eq 0) {
        Write-BtLog "[$ScenarioId] No enabled Conditional Access policy found for: $Reason" 'INFO'
        return
    }
    $failed = @()
    foreach ($p in $hits) {
        if ($Context.WhatIf) {
            Write-BtLog "[$ScenarioId] WhatIf: would disable CA policy '$($p.DisplayName)' ($Reason)." 'INFO'
            continue
        }
        try {
            $prior = @{ state = [string]$p.State }
            Update-MgIdentityConditionalAccessPolicy -ConditionalAccessPolicyId $p.Id -State 'disabled' -ErrorAction Stop
            Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Modified -ObjectType ConditionalAccessPolicy `
                -ObjectId $p.Id -PriorState $prior -Detail "disabled '$($p.DisplayName)' ($Reason)" | Out-Null
            Write-BtLog "[$ScenarioId] Disabled CA policy '$($p.DisplayName)' ($Reason)." 'OK'
        }
        catch {
            $failed += "'$($p.DisplayName)': $_"
            Write-BtLog "[$ScenarioId] could not disable CA policy '$($p.DisplayName)': $_" 'ERROR'
        }
    }
    if ($failed.Count -gt 0) { throw "$($failed.Count) CA policy change(s) failed: $($failed -join '; ')" }
}

function New-BtCaPolicy {
    <#
    .SYNOPSIS
        Creates ONE deliberately flawed Conditional Access policy named -DisplayName, skipped when a policy with that
        name already exists. Callers only pass report-only or disabled bodies (never 'enabled'), so a policy created
        here can never block or lock out anybody. Ledgered ConditionalAccessPolicy/Created. Returns the policy, or
        $null when skipped or under WhatIf.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [string] $DisplayName,
        [Parameter(Mandatory)] [hashtable] $Body,
        [string] $Why
    )
    if ($Body['state'] -eq 'enabled') { throw "New-BtCaPolicy refuses to create an enabled policy ('$DisplayName')." }
    $all = Invoke-BtGraphJson -Method GET -Uri '/v1.0/identity/conditionalAccess/policies'
    if (@($all.value | Where-Object { $_.displayName -eq $DisplayName }).Count -gt 0) {
        Write-BtLog "[$ScenarioId] Conditional Access policy '$DisplayName' already exists - nothing to change." 'INFO'
        return $null
    }
    if ($Context.WhatIf) {
        Write-BtLog "[$ScenarioId] WhatIf: would create Conditional Access policy '$DisplayName' (state $($Body['state'])) : $Why" 'INFO'
        return $null
    }
    $full = @{} + $Body
    $full['displayName'] = $DisplayName
    $p = Invoke-BtGraphJson -Method POST -Uri '/v1.0/identity/conditionalAccess/policies' -Body $full
    Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Created -ObjectType ConditionalAccessPolicy -ObjectId $p.id `
        -Detail "created CA policy '$DisplayName' ($Why)" | Out-Null
    Write-BtLog "[$ScenarioId] created Conditional Access policy '$DisplayName' (state $($Body['state'])) : $Why" 'OK'
    $p
}

function New-BtEmCatalogWithGroup {
    <#
    .SYNOPSIS
        Entitlement management building block for ENT-25A/B: a BT365 security group, a BT365 catalog, and the group
        added to the catalog as a resource. Group = EntraGroup/Created, catalog = GraphResource/Created (revert deletes
        the catalog, then the group). Returns @{ GroupId; CatalogId } or $null when skipped / WhatIf.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [string] $Prefix,
        [string] $Why
    )
    $gName = "$Prefix-governed-group"
    $cName = "$Prefix-catalog"
    $g = Invoke-BtGraphJson -Method GET -Uri ("/v1.0/groups?`$filter=displayName eq '$gName'&`$select=id")
    $c = Invoke-BtGraphJson -Method GET -Uri ("/v1.0/identityGovernance/entitlementManagement/catalogs?`$filter=displayName eq '$cName'")
    if (@($g.value).Count -gt 0 -or @($c.value).Count -gt 0) {
        Write-BtLog "[$ScenarioId] '$gName' or '$cName' already exists - nothing to change." 'INFO'
        return $null
    }
    if ($Context.WhatIf) {
        Write-BtLog "[$ScenarioId] WhatIf: would create group '$gName', catalog '$cName' and add the group as a catalog resource : $Why" 'INFO'
        return $null
    }
    $group = Invoke-BtGraphJson -Method POST -Uri '/v1.0/groups' -Body @{
        displayName = $gName; mailEnabled = $false; securityEnabled = $true
        mailNickname = ($gName -replace '[^A-Za-z0-9]', '').ToLower()
    }
    Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Created -ObjectType EntraGroup -ObjectId $group.id -Detail "group '$gName'" | Out-Null

    $cat = Invoke-BtGraphJson -Method POST -Uri '/v1.0/identityGovernance/entitlementManagement/catalogs' -Body @{
        displayName = $cName; description = 'BadTenant365 lab catalog'; state = 'published'; isExternallyVisible = $false
    }
    Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Created -ObjectType GraphResource `
        -ObjectId "/v1.0/identityGovernance/entitlementManagement/catalogs/$($cat.id)" -Detail "catalog '$cName'" | Out-Null

    # A just-created group is not always visible to entitlement management yet: wait, then retry.
    Start-Sleep -Seconds 20
    $added = $false
    for ($i = 1; $i -le 5 -and -not $added; $i++) {
        try {
            Invoke-BtGraphJson -Method POST -Uri '/v1.0/identityGovernance/entitlementManagement/resourceRequests' -Body @{
                requestType = 'adminAdd'
                resource    = @{ originId = $group.id; originSystem = 'AadGroup' }
                catalog     = @{ id = $cat.id }
            } | Out-Null
            $added = $true
        }
        catch { if ($i -eq 5) { throw }; Start-Sleep -Seconds (10 * $i) }
    }
    Write-BtLog "[$ScenarioId] created group '$gName' and catalog '$cName' with the group as a catalog resource : $Why" 'OK'
    @{ GroupId = $group.id; CatalogId = $cat.id }
}

function Disable-BtSecurityDefaults {
    <#
    .SYNOPSIS
        Turns Security Defaults off (it enforces MFA, blocks legacy auth). Ledgered as SecurityDefaultsPolicy.
        Known limitation: re-enabling fails while any CA policy is enabled.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Context,
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [string] $Reason
    )
    Import-Module Microsoft.Graph.Identity.SignIns -ErrorAction Stop
    $sd = Get-MgPolicyIdentitySecurityDefaultEnforcementPolicy -ErrorAction Stop
    if (-not $sd.IsEnabled) {
        Write-BtLog "[$ScenarioId] Security Defaults already off." 'INFO'
        return
    }
    if ($Context.WhatIf) {
        Write-BtLog "[$ScenarioId] WhatIf: would turn Security Defaults OFF ($Reason)." 'INFO'
        return
    }
    Update-MgPolicyIdentitySecurityDefaultEnforcementPolicy -IsEnabled:$false -ErrorAction Stop
    Add-BtLedgerEntry -ScenarioId $ScenarioId -Action Modified -ObjectType SecurityDefaultsPolicy `
        -ObjectId 'identitySecurityDefaultsEnforcementPolicy' -PriorState @{ isEnabled = $true } `
        -Detail "Security Defaults disabled ($Reason)" | Out-Null
    Write-BtLog "[$ScenarioId] Security Defaults turned off ($Reason)." 'OK'
}
