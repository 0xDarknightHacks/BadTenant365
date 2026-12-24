<#
    Scenario ENT-10A - Conditional Access policy without a break-glass exclusion   (split from ENT-10)
    Workload   : Entra ID    Write path : Graph (v1.0 identity/conditionalAccess/policies)
    Vulnerable state:
      A policy that targets all users and all apps with an MFA grant control and excludes NOBODY (no emergency-access /
      break-glass account or group), so one misconfiguration or MFA outage would lock every admin out.
    Safety: the policy is created in REPORT-ONLY state ('enabledForReportingButNotEnforced') and never enabled, so it
      cannot block or prompt anyone. Created = ConditionalAccessPolicy/Created (revert deletes it).
    Checks: ENT-10's MT.* list was not mapped per defect; the mapping is unverified.
#>
function Deploy-BtENT10A {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    New-BtCaPolicy -Context $Context -ScenarioId 'ENT-10A' -DisplayName 'BT365-ENT10A All users, no break-glass exclusion (report-only)' `
        -Why 'all users and apps, MFA, no exclusions at all' -Body @{
            state         = 'enabledForReportingButNotEnforced'
            conditions    = @{
                clientAppTypes = @('all')
                applications   = @{ includeApplications = @('All') }
                users          = @{ includeUsers = @('All') }
            }
            grantControls = @{ operator = 'OR'; builtInControls = @('mfa') }
        } | Out-Null
}
