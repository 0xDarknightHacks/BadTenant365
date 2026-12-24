<#
    Scenario ENT-12 - Users can create groups and Teams
    Workload   : Entra ID
    Write path : Graph (policies/authorizationPolicy, groupSettings)
    Risk       : Low    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Security and Microsoft 365 group creation open to all users.
    Source checks: CIS.M365.5.1.3.1, CIS.M365.5.1.3.4, MT.1055, MT.1069

    Approach:
      1. authorizationPolicy.defaultUserRolePermissions.allowedToCreateSecurityGroups = true.
      2. If a 'Group.Unified' directory setting exists with EnableGroupCreation=false, set it to true
         (the setting object is ledgered with its original values; revert PATCHes them back).
         If no such setting exists, Microsoft 365 group creation is already open (default) - no-op.
    Graph permissions: Policy.ReadWrite.Authorization, Directory.ReadWrite.All.
#>
function Deploy-BtENT12 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $failed = @()

    try {
        Set-BtGraphSetting -Context $Context -ScenarioId 'ENT-12' -Uri '/v1.0/policies/authorizationPolicy' `
            -Label 'authorizationPolicy (security group creation)' `
            -Desired @{ defaultUserRolePermissions = @{ allowedToCreateSecurityGroups = $true } }
    }
    catch { $failed += "security group creation: $_"; Write-BtLog "[ENT-12] security group creation failed: $_" 'ERROR' }

    try {
        $gs  = Invoke-BtGraphJson -Method GET -Uri '/v1.0/groupSettings'
        $uni = @($gs.value | Where-Object { $_.displayName -eq 'Group.Unified' }) | Select-Object -First 1
        if (-not $uni) {
            Write-BtLog "[ENT-12] No 'Group.Unified' setting - Microsoft 365 group creation already open." 'INFO'
        }
        else {
            $vals   = @($uni.values)
            $enable = $vals | Where-Object { $_.name -eq 'EnableGroupCreation' } | Select-Object -First 1
            if ($enable -and ("$($enable.value)" -ieq 'true')) {
                Write-BtLog "[ENT-12] M365 group creation already enabled." 'INFO'
            }
            elseif ($Context.WhatIf) {
                Write-BtLog "[ENT-12] WhatIf: would set Group.Unified EnableGroupCreation=true." 'INFO'
            }
            else {
                $original = @($vals | ForEach-Object { @{ name = $_.name; value = $_.value } })
                $newVals  = @($vals | Where-Object { $_.name -ne 'EnableGroupCreation' } | ForEach-Object { @{ name = $_.name; value = $_.value } })
                $newVals += @{ name = 'EnableGroupCreation'; value = 'true' }
                $uri = "/v1.0/groupSettings/$($uni.id)"
                Invoke-BtGraphJson -Method PATCH -Uri $uri -Body @{ values = $newVals } | Out-Null
                Add-BtLedgerEntry -ScenarioId 'ENT-12' -Action Modified -ObjectType GraphResource -ObjectId $uri `
                    -PriorState @{ values = $original } -Detail 'Group.Unified EnableGroupCreation=true' | Out-Null
                Write-BtLog "[ENT-12] Microsoft 365 group creation opened to all users." 'OK'
            }
        }
    }
    catch { $failed += "M365 group creation: $_"; Write-BtLog "[ENT-12] M365 group creation failed: $_" 'ERROR' }

    if ($failed.Count -gt 0) { throw "ENT-12 partially failed: $($failed -join '; ')" }
}
