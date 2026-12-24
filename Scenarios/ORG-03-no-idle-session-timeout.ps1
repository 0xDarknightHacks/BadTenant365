<#
    Scenario ORG-03 - No idle session timeout
    Workload   : Entra ID (org-wide)
    Write path : Graph (read-only: policies/activityBasedTimeoutPolicies)
    Risk       : Low    Status: Verify write path
    Vulnerable state:
      Unmanaged browsers never time out.
    Source checks: CIS.M365.1.3.2, DISA.V-270200

    ASSERTION-ONLY BY DESIGN. No idle-session-timeout policy is the default. The CIS check itself reads the
    Microsoft 365 admin center "Idle session timeout" setting, which has no documented Graph write API, and
    an existing activityBasedTimeoutPolicy cannot be deleted by this tool and restored with the same
    identity. So the scenario only reports: INFO when no such policy exists, WARN listing policies if some do.
    No ledger entries.
#>
function Deploy-BtORG03 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $pol = Invoke-BtGraphJson -Method GET -Uri '/v1.0/policies/activityBasedTimeoutPolicies'
    $n = @($pol.value).Count
    if ($n -eq 0) {
        Write-BtLog '[ORG-03] No activity-based timeout policy exists - tenant is already in the vulnerable state (the admin-center idle-session setting is not readable via Graph).' 'INFO'
    }
    else {
        $names = (@($pol.value) | ForEach-Object { $_.displayName }) -join '; '
        Write-BtLog "[ORG-03] $n activity-based timeout policy(ies) exist and were NOT removed: $names." 'WARN'
    }
}
