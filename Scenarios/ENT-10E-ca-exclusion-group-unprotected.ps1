<#
    Scenario ENT-10E - Conditional Access exclusion group is unprotected   (split from ENT-10)
    Workload   : Entra ID    Write path : Graph (v1.0 groups, identity/conditionalAccess/policies)
    Vulnerable state:
      A Conditional Access policy excludes a plain security group (assignable membership, not role-assignable, no owner
      restriction), so anyone who can edit that group can exempt themselves from the policy.
    Safety: the policy is REPORT-ONLY and never enabled. The group is empty. Ledger: EntraGroup/Created (group),
      ConditionalAccessPolicy/Created (policy); revert deletes the policy first, then the group.
#>
function Deploy-BtENT10E {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $gName = 'BT365-ENT10E-ca-exclusion-group'
    $pName = 'BT365-ENT10E MFA policy excluding an unprotected group (report-only)'

    $existing = Invoke-BtGraphJson -Method GET -Uri ("/v1.0/groups?`$filter=displayName eq '$gName'&`$select=id")
    $group = @($existing.value) | Select-Object -First 1

    if ($Context.WhatIf) {
        if (-not $group) { Write-BtLog "[ENT-10E] WhatIf: would create security group '$gName'." 'INFO' }
        New-BtCaPolicy -Context $Context -ScenarioId 'ENT-10E' -DisplayName $pName -Why 'excludes the unprotected group' -Body @{ state = 'enabledForReportingButNotEnforced' } | Out-Null
        return
    }

    if (-not $group) {
        $group = Invoke-BtGraphJson -Method POST -Uri '/v1.0/groups' -Body @{
            displayName = $gName; mailEnabled = $false; securityEnabled = $true; mailNickname = 'bt365ent10ecaexclusion'
        }
        Add-BtLedgerEntry -ScenarioId 'ENT-10E' -Action Created -ObjectType EntraGroup -ObjectId $group.id -Detail "group '$gName'" | Out-Null
        Write-BtLog "[ENT-10E] created security group '$gName'." 'OK'
    }

    # The new group may not be visible to Conditional Access for a few seconds: retry on the not-found errors.
    Invoke-BtGraphRetry -MaxAttempts 6 -Script {
        New-BtCaPolicy -Context $Context -ScenarioId 'ENT-10E' -DisplayName $pName -Why "excludes unprotected group '$gName'" -Body @{
            state         = 'enabledForReportingButNotEnforced'
            conditions    = @{
                clientAppTypes = @('all')
                applications   = @{ includeApplications = @('All') }
                users          = @{ includeUsers = @('All'); excludeGroups = @($group.id) }
            }
            grantControls = @{ operator = 'OR'; builtInControls = @('mfa') }
        } | Out-Null
    }
}
