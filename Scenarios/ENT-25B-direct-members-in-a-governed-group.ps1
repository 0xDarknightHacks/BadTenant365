<#
    Scenario ENT-25B - Direct member in an entitlement-managed group   (split from ENT-25: "direct members in governed groups")
    Workload   : Entra ID    Write path : Graph (v1.0 identityGovernance/entitlementManagement, groups, users)
    Licensing  : Entra ID P2 / ID Governance
    Vulnerable state:
      A group that is a catalog resource (so access should only come through access packages) has a member added
      DIRECTLY, bypassing entitlement management.
    Objects: BT365 group + catalog (as ENT-25A, prefix bt365-ent25b), plus the user 'bt365-ent25b-member' (random password,
      never logged; it is created disabled-for-use only by being a throw-away lab user) added to the group directly.
    Ledger: EntraGroup/Created, GraphResource/Created (catalog), EntraUser/Created. Revert deletes user, catalog, group.
    Assumptions to verify live: see ENT-25A; the new user may need a few seconds before it can be added to the group.
#>
function Deploy-BtENT25B {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $r = New-BtEmCatalogWithGroup -Context $Context -ScenarioId 'ENT-25B' -Prefix 'BT365-ent25b' `
        -Why 'governed group that also gets a direct member'
    if (-not $r) { return }

    $domain = $Context.Config.organization
    if (-not $domain) { throw 'ENT-25B: config "organization" (tenant domain) is required to build the lab user principal name.' }
    $upn  = "bt365-ent25b-member@$domain"
    $user = Invoke-BtGraphJson -Method POST -Uri '/v1.0/users' -Body @{
        accountEnabled = $true
        displayName    = 'BT365 ENT-25B direct member'
        mailNickname   = 'bt365-ent25b-member'
        userPrincipalName = $upn
        passwordProfile   = @{ password = (New-BtRandomPassword); forceChangePasswordNextSignIn = $true }
    }
    Add-BtLedgerEntry -ScenarioId 'ENT-25B' -Action Created -ObjectType EntraUser -ObjectId $user.id -Detail "user $upn" | Out-Null

    Invoke-BtGraphRetry -MaxAttempts 8 -Script {
        Invoke-BtGraphJson -Method POST -Uri "/v1.0/groups/$($r.GroupId)/members/`$ref" -Body @{
            '@odata.id' = "https://graph.microsoft.com/v1.0/directoryObjects/$($user.id)"
        } | Out-Null
    }
    Write-BtLog "[ENT-25B] added $upn directly to the governed group (membership goes away when the group is deleted)." 'OK'
}
