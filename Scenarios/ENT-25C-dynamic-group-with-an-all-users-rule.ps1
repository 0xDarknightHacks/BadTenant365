<#
    Scenario ENT-25C - Dynamic group with a risky membership rule   (split from ENT-25: "risky rules")
    Workload   : Entra ID    Write path : Graph (v1.0 groups)
    Licensing  : Entra ID P1 or higher (dynamic membership)
    Vulnerable state:
      A dynamic security group whose rule matches every enabled user ('(user.accountEnabled -eq true)'): if such a group
      is ever used to grant access, everyone gets it.
    Blast radius: the group is named BT365-..., is NOT role-assignable and is granted nothing, so it only holds members.
    Ledger: EntraGroup/Created (revert deletes the group).
#>
function Deploy-BtENT25C {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $name = 'BT365-ent25c-all-users-dynamic'
    $existing = Invoke-BtGraphJson -Method GET -Uri ("/v1.0/groups?`$filter=displayName eq '$name'&`$select=id")
    if (@($existing.value).Count -gt 0) {
        Write-BtLog "[ENT-25C] group '$name' already exists - nothing to change." 'INFO'
        return
    }
    if ($Context.WhatIf) {
        Write-BtLog "[ENT-25C] WhatIf: would create dynamic security group '$name' with rule (user.accountEnabled -eq true)." 'INFO'
        return
    }
    $g = Invoke-BtGraphJson -Method POST -Uri '/v1.0/groups' -Body @{
        displayName = $name; mailEnabled = $false; securityEnabled = $true
        mailNickname = 'bt365ent25callusersdynamic'
        groupTypes = @('DynamicMembership')
        membershipRule = '(user.accountEnabled -eq true)'
        membershipRuleProcessingState = 'On'
    }
    Add-BtLedgerEntry -ScenarioId 'ENT-25C' -Action Created -ObjectType EntraGroup -ObjectId $g.id -Detail "dynamic group '$name' (all enabled users)" | Out-Null
    Write-BtLog "[ENT-25C] created dynamic group '$name' with an all-users rule." 'OK'
}
