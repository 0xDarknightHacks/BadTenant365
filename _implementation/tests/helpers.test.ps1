# Offline logic test for Private/Invoke-BtScenarioHelpers.ps1. No tenant contact; mocks the ledger and logger.
# Run from the repo root:  pwsh -NoProfile -File ./_implementation/tests/helpers.test.ps1
Import-Module ./BadTenant365.psd1 -Force
$m = Get-Module BadTenant365
& $m {
    $global:BtT = @{ Ledger = @(); Writes = @(); Fail = 0; Pass = 0; Results = @() }
    Set-Item Function:Add-BtLedgerEntry -Value { param($ScenarioId, $Action, $ObjectType, $ObjectId, $PriorState, $Detail) $global:BtT.Ledger += , @{ t = $ObjectType; id = $ObjectId; prior = $PriorState } }
    Set-Item Function:Write-BtLog -Value { param($Message, $Level) }
    function Check($name, $ok) { $global:BtT.Results += , @($name, [bool]$ok); if ($ok) { $global:BtT.Pass++ ; "PASS $name" } else { $global:BtT.Fail++ ; "FAIL $name" } }

    Check 'enum-ish string equal (case)'  (Test-BtSameValue 'On' 'on')
    Check 'array order-insensitive'       (Test-BtSameValue @('a', 'b') @('B', 'a'))
    Check 'null equals empty string'      (Test-BtSameValue $null '')
    Check 'different scalar'              (-not (Test-BtSameValue 'On' 'Off'))
    Check 'bool equal'                    (Test-BtSameValue $true $true)
    Check 'nested subset match'           (Test-BtSameValue @{ a = @{ b = 1; z = 9 } } @{ a = @{ b = 1 } })
    Check 'nested subset mismatch'        (-not (Test-BtSameValue @{ a = @{ b = 2 } } @{ a = @{ b = 1 } }))

    $ctx = [pscustomobject]@{ WhatIf = $false }
    $w   = { param($c) $global:BtT.Writes += , $c }

    $cur = [pscustomobject]@{ A = 'x'; B = $true; L = @('p', 'q') }
    Invoke-BtSettingChange -Context $ctx -ScenarioId T-1 -ObjectType HostedContentFilterPolicy -ObjectId Default -Current $cur -Desired @{ A = 'y'; B = $true; L = @('q', 'p') } -Write $w
    Check 'writes only differing props'   (($global:BtT.Writes.Count -eq 1) -and ($global:BtT.Writes[0].Keys.Count -eq 1) -and ($global:BtT.Writes[0].A -eq 'y'))
    Check 'ledger prior has old value'    (($global:BtT.Ledger.Count -eq 1) -and ($global:BtT.Ledger[0].prior.A -eq 'x') -and ($global:BtT.Ledger[0].prior.Keys.Count -eq 1))

    $global:BtT.Writes = @(); $global:BtT.Ledger = @()
    Invoke-BtSettingChange -Context $ctx -ScenarioId T-2 -ObjectType X -ObjectId Y -Current $cur -Desired @{ A = 'x' } -Write $w
    Check 'no-op when already vulnerable' (($global:BtT.Writes.Count -eq 0) -and ($global:BtT.Ledger.Count -eq 0))

    Invoke-BtSettingChange -Context ([pscustomobject]@{ WhatIf = $true }) -ScenarioId T-3 -ObjectType X -ObjectId Y -Current $cur -Desired @{ A = 'z' } -Write $w
    Check 'WhatIf writes nothing'         (($global:BtT.Writes.Count -eq 0) -and ($global:BtT.Ledger.Count -eq 0))

    $g = @{ defaultUserRolePermissions = @{ allowedToCreateApps = $false; allowedToCreateTenants = $true; other = 1 } }
    Invoke-BtSettingChange -Context $ctx -ScenarioId T-4 -ObjectType GraphResource -ObjectId /v1.0/x -Current $g `
        -Desired @{ defaultUserRolePermissions = @{ allowedToCreateApps = $true; allowedToCreateTenants = $true } } -Write $w
    $p = $global:BtT.Ledger[0].prior.defaultUserRolePermissions
    Check 'nested prior keeps only desired keys' (($p.allowedToCreateApps -eq $false) -and ($p.allowedToCreateTenants -eq $true) -and (-not $p.ContainsKey('other')))

    # Set-BtGraphSetting end to end (the write scriptblock must see $Uri and reach Invoke-BtGraphJson)
    $global:BtT.Patch = $null; $global:BtT.Ledger = @()
    Set-Item Function:Invoke-BtGraphJson -Value {
        param($Method, $Uri, $Body)
        if ($Method -eq 'GET') { @{ defaultUserRolePermissions = @{ allowedToCreateApps = $false } } }
        else { $global:BtT.Patch = @{ m = $Method; u = $Uri; b = $Body } }
    }
    Set-BtGraphSetting -Context $ctx -ScenarioId T-5 -Uri '/v1.0/policies/x' -Desired @{ defaultUserRolePermissions = @{ allowedToCreateApps = $true } }
    Check 'Set-BtGraphSetting PATCHes the right uri/body' (($global:BtT.Patch.m -eq 'PATCH') -and ($global:BtT.Patch.u -eq '/v1.0/policies/x') -and ($global:BtT.Patch.b.defaultUserRolePermissions.allowedToCreateApps -eq $true))
    Check 'Set-BtGraphSetting ledgers GraphResource with uri' (($global:BtT.Ledger[0].t -eq 'GraphResource') -and ($global:BtT.Ledger[0].id -eq '/v1.0/policies/x'))
    Check 'auth method odata type' ((Get-BtAuthMethodODataType 'Sms') -eq '#microsoft.graph.smsAuthenticationMethodConfiguration')

    # Set-BtDirectorySetting: modify path and create path
    $global:BtT.Calls = @(); $global:BtT.Ledger = @()
    Set-Item Function:Invoke-BtGraphJson -Value {
        param($Method, $Uri, $Body)
        $global:BtT.Calls += , @{ m = $Method; u = $Uri; b = $Body }
        if ($Method -eq 'GET') { @{ value = @(@{ id = 'S1'; displayName = 'Password Rule Settings'; values = @(@{ name = 'LockoutThreshold'; value = '10' }, @{ name = 'BannedPasswordList'; value = 'a' }) }) } }
        elseif ($Method -eq 'POST') { @{ id = 'NEW1' } }
    }
    Set-BtDirectorySetting -Context $ctx -ScenarioId T-6 -DisplayName 'Password Rule Settings' -TemplateId 'tpl' -Desired @{ LockoutThreshold = '50' }
    $patch = $global:BtT.Calls | Where-Object { $_.m -eq 'PATCH' }
    Check 'dir setting PATCH keeps other values' (($patch.u -eq '/v1.0/groupSettings/S1') -and (@($patch.b.values).Count -eq 2) -and (@($patch.b.values | Where-Object { $_.name -eq 'BannedPasswordList' -and $_.value -eq 'a' }).Count -eq 1) -and (@($patch.b.values | Where-Object { $_.name -eq 'LockoutThreshold' -and $_.value -eq '50' }).Count -eq 1))
    Check 'dir setting prior holds original list' (($global:BtT.Ledger[0].prior.values | Where-Object { $_.name -eq 'LockoutThreshold' }).value -eq '10')
    $global:BtT.Calls = @(); $global:BtT.Ledger = @()
    Set-BtDirectorySetting -Context $ctx -ScenarioId T-7 -DisplayName 'Other Setting' -TemplateId 'tpl' -Desired @{ K = 'v' }
    $post = $global:BtT.Calls | Where-Object { $_.m -eq 'POST' }
    Check 'dir setting POST when absent + ledger Created' (($post.b.templateId -eq 'tpl') -and ($global:BtT.Ledger[0].id -eq '/v1.0/groupSettings/NEW1'))
    $pw = New-BtRandomPassword
    Check 'random password complexity' (($pw.Length -ge 24) -and ($pw -cmatch '[A-Z]') -and ($pw -cmatch '[a-z]') -and ($pw -match '\d') -and ($pw -match '[^A-Za-z0-9]'))

    # New-BtLabApp: create path, exists path, WhatIf path
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.Exists = $false
    Set-Item Function:Invoke-BtGraphJson -Value {
        param($Method, $Uri, $Body)
        $global:BtT.Calls += , @{ m = $Method; u = $Uri; b = $Body }
        if ($Method -eq 'GET') { if ($global:BtT.Exists) { @{ value = @(@{ id = 'A0' }) } } else { @{ value = @() } } }
        elseif ($Method -eq 'POST') { @{ id = 'OBJ1'; appId = 'APP1' } }
    }
    $app = New-BtLabApp -Context $ctx -ScenarioId T-8 -DisplayName 'BT365-x' -Body @{ web = @{ redirectUris = @('http://localhost/a') } }
    $post = $global:BtT.Calls | Where-Object { $_.m -eq 'POST' }
    Check 'lab app created + body merged' (($app.id -eq 'OBJ1') -and ($post.b.displayName -eq 'BT365-x') -and ($post.b.signInAudience -eq 'AzureADMyOrg') -and ($post.b.web.redirectUris[0] -eq 'http://localhost/a'))
    Check 'lab app ledgered AppRegistration/Created' (($global:BtT.Ledger[0].t -eq 'AppRegistration') -and ($global:BtT.Ledger[0].id -eq 'OBJ1'))
    $global:BtT.Exists = $true; $global:BtT.Ledger = @()
    $app2 = New-BtLabApp -Context $ctx -ScenarioId T-9 -DisplayName 'BT365-x'
    Check 'lab app skipped when it exists' (($null -eq $app2) -and ($global:BtT.Ledger.Count -eq 0))
    $global:BtT.Exists = $false
    $app3 = New-BtLabApp -Context ([pscustomobject]@{ WhatIf = $true }) -ScenarioId T-10 -DisplayName 'BT365-y'
    Check 'lab app WhatIf creates nothing' (($null -eq $app3) -and ($global:BtT.Ledger.Count -eq 0))

    # Get-BtPresentProps keeps only properties the object exposes
    $pp = Get-BtPresentProps -Current ([pscustomobject]@{ A = 1; B = 2 }) -Want @{ A = 5; C = 6 } -ScenarioId T-11 -Label 'x'
    Check 'present props keeps only exposed' (($pp.Count -eq 1) -and ($pp.A -eq 5))
    $pp2 = Get-BtPresentProps -Current ([pscustomobject]@{ A = 1 }) -Want @{ Z = 1 } -ScenarioId T-12 -Label 'x'
    Check 'present props empty when none exposed' ($pp2.Count -eq 0)

    # ======== Round-2 helpers (mock-only, no tenant contact). Check names start with "<Helper>:" for the per-helper summary. ========
    Set-Item Function:Add-BtLedgerEntry -Value { param($ScenarioId, $Action, $ObjectType, $ObjectId, $PriorState, $Detail) $global:BtT.Ledger += , @{ s = $ScenarioId; a = $Action; t = $ObjectType; id = $ObjectId; prior = $PriorState } }
    Set-Item Function:Start-Sleep -Value { param($Seconds, $Milliseconds) }
    Set-Item Function:Invoke-BtGraphJson -Value {
        param($Method, $Uri, $Body)
        $global:BtT.Calls += , @{ m = $Method; u = $Uri; b = $Body }
        if ($Method -eq 'GET') { return @{ value = @($global:BtT.GetValue) } }
        if ($Uri -match '/groups$')               { return @{ id = 'G1' } }
        if ($Uri -match 'catalogs$')              { return @{ id = 'C1' } }
        if ($Uri -match 'resourceRequests$') {
            $global:BtT.RrCount++
            if ($global:BtT.RrFail -ge $global:BtT.RrCount) { throw 'group not visible yet' }
            return @{}
        }
        return @{ id = 'P1' }
    }
    $wi = [pscustomobject]@{ WhatIf = $true }

    # ---- New-BtCaPolicy
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.GetValue = @()
    $threw = $false; try { New-BtCaPolicy -Context $ctx -ScenarioId T-20 -DisplayName 'BT365-t' -Body @{ state = 'enabled' } | Out-Null } catch { $threw = $true }
    Check 'New-BtCaPolicy: refuses an enabled policy, no call, no ledger' ($threw -and (@($global:BtT.Calls).Count -eq 0) -and ($global:BtT.Ledger.Count -eq 0))
    $pol  = New-BtCaPolicy -Context $ctx -ScenarioId T-21 -DisplayName 'BT365-t' -Body @{ state = 'disabled'; conditions = @{ x = 1 } } -Why 'because'
    $post = @($global:BtT.Calls | Where-Object { $_.m -eq 'POST' })
    Check 'New-BtCaPolicy: POSTs once to the CA policies path' (($post.Count -eq 1) -and ($post[0].u -eq '/v1.0/identity/conditionalAccess/policies'))
    Check 'New-BtCaPolicy: body carries displayName and keeps state and conditions' (($post[0].b.displayName -eq 'BT365-t') -and ($post[0].b.state -eq 'disabled') -and ($post[0].b.conditions.x -eq 1))
    Check 'New-BtCaPolicy: ledgers ConditionalAccessPolicy/Created with the new id and returns it' (($global:BtT.Ledger.Count -eq 1) -and ($global:BtT.Ledger[0].t -eq 'ConditionalAccessPolicy') -and ($global:BtT.Ledger[0].a -eq 'Created') -and ($global:BtT.Ledger[0].id -eq 'P1') -and ($pol.id -eq 'P1'))
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.GetValue = @(@{ displayName = 'BT365-t' })
    $pol2 = New-BtCaPolicy -Context $ctx -ScenarioId T-22 -DisplayName 'BT365-t' -Body @{ state = 'disabled' }
    Check 'New-BtCaPolicy: skips when a policy with that name exists (no POST, no ledger)' (($null -eq $pol2) -and (@($global:BtT.Calls | Where-Object { $_.m -eq 'POST' }).Count -eq 0) -and ($global:BtT.Ledger.Count -eq 0))
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.GetValue = @()
    $pol3 = New-BtCaPolicy -Context $wi -ScenarioId T-23 -DisplayName 'BT365-t' -Body @{ state = 'disabled' }
    Check 'New-BtCaPolicy: WhatIf creates nothing' (($null -eq $pol3) -and (@($global:BtT.Calls | Where-Object { $_.m -eq 'POST' }).Count -eq 0) -and ($global:BtT.Ledger.Count -eq 0))

    # ---- New-BtEmCatalogWithGroup
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.GetValue = @(); $global:BtT.RrCount = 0; $global:BtT.RrFail = 0
    $r    = New-BtEmCatalogWithGroup -Context $ctx -ScenarioId T-25 -Prefix 'BT365-ent25a' -Why 'w'
    $post = @($global:BtT.Calls | Where-Object { $_.m -eq 'POST' })
    Check 'New-BtEmCatalogWithGroup: POST order is group, catalog, resource request' (($post.Count -eq 3) -and ($post[0].u -eq '/v1.0/groups') -and ($post[1].u -match 'entitlementManagement/catalogs$') -and ($post[2].u -match 'entitlementManagement/resourceRequests$'))
    Check 'New-BtEmCatalogWithGroup: group is security-only with the derived name and nickname' (($post[0].b.displayName -eq 'BT365-ent25a-governed-group') -and ($post[0].b.securityEnabled -eq $true) -and ($post[0].b.mailEnabled -eq $false) -and ($post[0].b.mailNickname -ceq 'bt365ent25agovernedgroup'))
    Check 'New-BtEmCatalogWithGroup: catalog is published and not externally visible' (($post[1].b.displayName -eq 'BT365-ent25a-catalog') -and ($post[1].b.state -eq 'published') -and ($post[1].b.isExternallyVisible -eq $false))
    Check 'New-BtEmCatalogWithGroup: resource request is adminAdd with the group and catalog ids' (($post[2].b.requestType -eq 'adminAdd') -and ($post[2].b.resource.originId -eq 'G1') -and ($post[2].b.resource.originSystem -eq 'AadGroup') -and ($post[2].b.catalog.id -eq 'C1'))
    Check 'New-BtEmCatalogWithGroup: ledger = EntraGroup/Created then GraphResource/Created (catalog path)' (($global:BtT.Ledger.Count -eq 2) -and ($global:BtT.Ledger[0].t -eq 'EntraGroup') -and ($global:BtT.Ledger[0].id -eq 'G1') -and ($global:BtT.Ledger[1].t -eq 'GraphResource') -and ($global:BtT.Ledger[1].a -eq 'Created') -and ($global:BtT.Ledger[1].id -eq '/v1.0/identityGovernance/entitlementManagement/catalogs/C1'))
    Check 'New-BtEmCatalogWithGroup: returns GroupId and CatalogId' (($r.GroupId -eq 'G1') -and ($r.CatalogId -eq 'C1'))
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.RrCount = 0; $global:BtT.RrFail = 2
    $r2 = New-BtEmCatalogWithGroup -Context $ctx -ScenarioId T-26 -Prefix 'BT365-ent25a'
    $rr = @($global:BtT.Calls | Where-Object { $_.m -eq 'POST' -and $_.u -match 'resourceRequests$' })
    Check 'New-BtEmCatalogWithGroup: retries the resource request until it is accepted (3 tries)' (($rr.Count -eq 3) -and ($r2.CatalogId -eq 'C1'))
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.RrCount = 0; $global:BtT.RrFail = 99
    $threw = $false; try { New-BtEmCatalogWithGroup -Context $ctx -ScenarioId T-27 -Prefix 'BT365-ent25a' | Out-Null } catch { $threw = $true }
    $rr = @($global:BtT.Calls | Where-Object { $_.m -eq 'POST' -and $_.u -match 'resourceRequests$' })
    Check 'New-BtEmCatalogWithGroup: gives up after 5 tries, throws, and keeps the group and catalog in the ledger' ($threw -and ($rr.Count -eq 5) -and ($global:BtT.Ledger.Count -eq 2))
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.RrCount = 0; $global:BtT.RrFail = 0; $global:BtT.GetValue = @(@{ id = 'x' })
    $r3 = New-BtEmCatalogWithGroup -Context $ctx -ScenarioId T-28 -Prefix 'BT365-ent25a'
    Check 'New-BtEmCatalogWithGroup: skips when the group or catalog already exists' (($null -eq $r3) -and (@($global:BtT.Calls | Where-Object { $_.m -eq 'POST' }).Count -eq 0) -and ($global:BtT.Ledger.Count -eq 0))
    $global:BtT.Calls = @(); $global:BtT.Ledger = @(); $global:BtT.GetValue = @()
    $r4 = New-BtEmCatalogWithGroup -Context $wi -ScenarioId T-29 -Prefix 'BT365-ent25a'
    Check 'New-BtEmCatalogWithGroup: WhatIf creates nothing' (($null -eq $r4) -and (@($global:BtT.Calls | Where-Object { $_.m -eq 'POST' }).Count -eq 0) -and ($global:BtT.Ledger.Count -eq 0))

    # ---- SharePoint site wrappers, PnP flavour (the one used on Linux). The PnP cmdlets are replaced by recording mocks.
    $script:BtSharePointFlavor = 'PnP'
    $global:BtT.Calls = @()
    Set-Item Function:Get-PnPTenantSite    -Value { [CmdletBinding()] param($Identity) $global:BtT.Calls += , @{ f = 'Get-PnPTenantSite'; Identity = $Identity }; if ("$Identity" -like '*missing*') { throw 'not found' }; [pscustomobject]@{ Url = $Identity } }
    Set-Item Function:New-PnPTenantSite    -Value { [CmdletBinding()] param($Title, $Url, $Owner, $TimeZone, $Template, [switch] $Wait) $global:BtT.Calls += , @{ f = 'New-PnPTenantSite'; Title = $Title; Url = $Url; Owner = $Owner; TimeZone = $TimeZone; Template = $Template; Wait = [bool]$Wait } }
    Set-Item Function:Set-PnPTenantSite    -Value { [CmdletBinding()] param($Identity, $Owners) $global:BtT.Calls += , @{ f = 'Set-PnPTenantSite'; Identity = $Identity; Owners = @($Owners) } }
    Set-Item Function:Remove-PnPTenantSite -Value { [CmdletBinding()] param($Url, [switch] $Force, [switch] $SkipRecycleBin) $global:BtT.Calls += , @{ f = 'Remove-PnPTenantSite'; Url = $Url; Force = [bool]$Force; Skip = [bool]$SkipRecycleBin } }
    $site = Get-BtSpoSite -Url 'https://t.sharepoint.com/sites/a'
    Check 'Get-BtSpoSite: PnP flavour returns the site from Get-PnPTenantSite' (($site.Url -eq 'https://t.sharepoint.com/sites/a') -and ($global:BtT.Calls[-1].f -eq 'Get-PnPTenantSite'))
    $none = Get-BtSpoSite -Url 'https://t.sharepoint.com/sites/missing'
    Check 'Get-BtSpoSite: returns $null instead of throwing when the lookup fails' ($null -eq $none)
    $global:BtT.Calls = @()
    New-BtSpoSite -Url 'https://t.sharepoint.com/sites/a' -Title 'BT365 A' -Owner 'o@x.com'
    $c = $global:BtT.Calls[-1]
    Check 'New-BtSpoSite: PnP flavour passes title, url, owner, STS#3, time zone 4 and -Wait' (($c.f -eq 'New-PnPTenantSite') -and ($c.Title -eq 'BT365 A') -and ($c.Url -eq 'https://t.sharepoint.com/sites/a') -and ($c.Owner -eq 'o@x.com') -and ($c.Template -eq 'STS#3') -and ($c.TimeZone -eq 4) -and $c.Wait)
    Add-BtSpoSiteAdmin -Url 'https://t.sharepoint.com/sites/a' -Admins @('a@x.com', 'b@x.com')
    $c = $global:BtT.Calls[-1]
    Check 'Add-BtSpoSiteAdmin: PnP flavour sets all admins in one Set-PnPTenantSite -Owners call' (($c.f -eq 'Set-PnPTenantSite') -and ($c.Identity -eq 'https://t.sharepoint.com/sites/a') -and ($c.Owners.Count -eq 2) -and ($c.Owners -contains 'b@x.com'))
    Remove-BtSpoSite -Url 'https://t.sharepoint.com/sites/a'
    $c = $global:BtT.Calls[-1]
    Check 'Remove-BtSpoSite: PnP flavour deletes with -Force and -SkipRecycleBin' (($c.f -eq 'Remove-PnPTenantSite') -and ($c.Url -eq 'https://t.sharepoint.com/sites/a') -and $c.Force -and $c.Skip)

    # ---- SharePoint site wrappers, SPO flavour: argument shapes only (mocks; the real SPO module was never run here)
    $script:BtSharePointFlavor = 'SPO'
    $global:BtT.Calls = @()
    Set-Item Function:Get-SPOSite           -Value { [CmdletBinding()] param($Identity) $global:BtT.Calls += , @{ f = 'Get-SPOSite'; Identity = $Identity }; [pscustomobject]@{ Url = $Identity } }
    Set-Item Function:New-SPOSite           -Value { [CmdletBinding()] param($Url, $Owner, $StorageQuota, $Title, $Template) $global:BtT.Calls += , @{ f = 'New-SPOSite'; Url = $Url; Owner = $Owner; Title = $Title; Template = $Template } }
    Set-Item Function:Set-SPOUser           -Value { [CmdletBinding()] param($Site, $LoginName, $IsSiteCollectionAdmin) $global:BtT.Calls += , @{ f = 'Set-SPOUser'; Site = $Site; Login = $LoginName; Admin = [bool]$IsSiteCollectionAdmin } }
    Set-Item Function:Remove-SPOSite        -Value { [CmdletBinding(SupportsShouldProcess)] param($Identity) $global:BtT.Calls += , @{ f = 'Remove-SPOSite'; Identity = $Identity } }
    Set-Item Function:Remove-SPODeletedSite -Value { [CmdletBinding(SupportsShouldProcess)] param($Identity) $global:BtT.Calls += , @{ f = 'Remove-SPODeletedSite'; Identity = $Identity } }
    $site = Get-BtSpoSite -Url 'https://t.sharepoint.com/sites/a'
    Check 'Get-BtSpoSite: SPO flavour reads through Get-SPOSite' (($site.Url -eq 'https://t.sharepoint.com/sites/a') -and ($global:BtT.Calls[-1].f -eq 'Get-SPOSite'))
    $global:BtT.Calls = @()
    New-BtSpoSite -Url 'https://t.sharepoint.com/sites/a' -Title 'BT365 A' -Owner 'o@x.com'
    $c = $global:BtT.Calls[-1]
    Check 'New-BtSpoSite: SPO flavour calls New-SPOSite with url, owner, title and STS#3' (($c.f -eq 'New-SPOSite') -and ($c.Url -eq 'https://t.sharepoint.com/sites/a') -and ($c.Owner -eq 'o@x.com') -and ($c.Title -eq 'BT365 A') -and ($c.Template -eq 'STS#3'))
    $global:BtT.Calls = @()
    Add-BtSpoSiteAdmin -Url 'https://t.sharepoint.com/sites/a' -Admins @('a@x.com', 'b@x.com')
    Check 'Add-BtSpoSiteAdmin: SPO flavour calls Set-SPOUser once per admin with IsSiteCollectionAdmin true' ((@($global:BtT.Calls | Where-Object { $_.f -eq 'Set-SPOUser' -and $_.Admin -and $_.Site -eq 'https://t.sharepoint.com/sites/a' }).Count -eq 2))
    $global:BtT.Calls = @()
    Remove-BtSpoSite -Url 'https://t.sharepoint.com/sites/a'
    Check 'Remove-BtSpoSite: SPO flavour removes the site, then its deleted-site entry' ((@($global:BtT.Calls).Count -eq 2) -and ($global:BtT.Calls[0].f -eq 'Remove-SPOSite') -and ($global:BtT.Calls[1].f -eq 'Remove-SPODeletedSite'))

    "---- per helper (new round-2 helpers)"
    foreach ($h in 'New-BtCaPolicy', 'New-BtEmCatalogWithGroup', 'Get-BtSpoSite', 'New-BtSpoSite', 'Add-BtSpoSiteAdmin', 'Remove-BtSpoSite') {
        $rs = @($global:BtT.Results | Where-Object { $_[0] -like "${h}:*" })
        $okc = @($rs | Where-Object { $_[1] }).Count
        "HELPER {0,-26} passed {1}, failed {2}" -f $h, $okc, ($rs.Count - $okc)
    }
    "---- passed $($global:BtT.Pass), failed $($global:BtT.Fail)"
}
