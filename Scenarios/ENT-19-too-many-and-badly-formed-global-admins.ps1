<#
    Scenario ENT-19 - Too many and badly formed Global Admins
    Workload   : Entra ID
    Write path : Graph (users, roleManagement/directory/roleAssignments)
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Extra Global Administrators.
    Source checks: CIS.M365.1.1.3, 1.1.4, CISA.MS.AAD.7.1, 7.2, MT.1032, MT.1027, MT.1028, MT.1029, MT.1025

    Approach: create 3 extra enabled users 'bt365-ga-extra-<n>@<initial domain>' (usageLocation US,
    random 24-char password that is never logged, stored or shown - reset it in the portal if you need to
    sign in) and give each a permanent Global Administrator assignment. Users are ledgered EntraUser/Created
    and assignments RoleAssignment/Created (existing handlers; revert removes the assignment before the user).
    Existing bt365-ga-extra-<n> users are skipped (not touched, not ledgered).
    PARTIAL: licensed / mailbox-enabled admins and service principals with secrets in top roles are NOT
    created (the 'extra Global Admins' check is the part implemented).
    Graph permissions: User.ReadWrite.All, RoleManagement.ReadWrite.Directory, Organization.Read.All.
#>
function Deploy-BtENT19 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $count  = 3
    $gaRole = '62e90394-69f5-4237-9190-012177145e10'   # Global Administrator (built-in role template id)

    $org    = Invoke-BtGraphJson -Method GET -Uri '/v1.0/organization?$select=verifiedDomains'
    $domain = @(@($org.value)[0].verifiedDomains | Where-Object { $_.isInitial }) | Select-Object -First 1
    if (-not $domain) { throw 'Could not determine the tenant initial domain.' }

    $failed = @()
    for ($i = 1; $i -le $count; $i++) {
        $upn = "bt365-ga-extra-$i@$($domain.name)"
        try {
            $existing = Invoke-BtGraphJson -Method GET -Uri ("/v1.0/users?`$filter=userPrincipalName eq '$upn'&`$select=id")
            if (@($existing.value).Count -gt 0) {
                Write-BtLog "[ENT-19] $upn already exists - skipped." 'INFO'
                continue
            }
            if ($Context.WhatIf) {
                Write-BtLog "[ENT-19] WhatIf: would create $upn and assign Global Administrator." 'INFO'
                continue
            }

            $user = Invoke-BtGraphJson -Method POST -Uri '/v1.0/users' -Body @{
                accountEnabled    = $true
                displayName       = "BT365 Extra Global Admin $i"
                mailNickname      = "bt365-ga-extra-$i"
                userPrincipalName = $upn
                usageLocation     = 'US'
                passwordProfile   = @{ forceChangePasswordNextSignIn = $true; password = (New-BtRandomPassword) }
            }
            Add-BtLedgerEntry -ScenarioId 'ENT-19' -Action Created -ObjectType EntraUser -ObjectId $user.id -Detail $upn | Out-Null

            # A new user can take a few seconds to be visible to the role service (replication lag, as seen live
            # with new apps), so retry the "principal does not exist" error.
            $ra = Invoke-BtGraphRetry -Script {
                Invoke-BtGraphJson -Method POST -Uri '/v1.0/roleManagement/directory/roleAssignments' -Body @{
                    principalId      = $user.id
                    roleDefinitionId = $gaRole
                    directoryScopeId = '/'
                }
            }
            Add-BtLedgerEntry -ScenarioId 'ENT-19' -Action Created -ObjectType RoleAssignment -ObjectId $ra.id `
                -Detail "Global Administrator -> $upn" | Out-Null
            Write-BtLog "[ENT-19] Created $upn with Global Administrator." 'OK'
        }
        catch {
            $failed += "${upn}: $_"
            Write-BtLog "[ENT-19] failed for ${upn}: $_" 'ERROR'
        }
    }

    if ($failed.Count -gt 0) { throw "ENT-19 partially failed: $($failed -join '; ')" }
}
