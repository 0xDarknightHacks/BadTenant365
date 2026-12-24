<#
    Scenario ENT-10D - Protective-looking Conditional Access block policy left in report-only   (split from ENT-10)
    Workload   : Entra ID    Write path : Graph (v1.0 identity/conditionalAccess/policies)
    Vulnerable state:
      A "Block legacy authentication" style policy (legacy client types, grant = block, all users, all apps) that sits
      in report-only forever, so it is listed as a control but enforces nothing.
    Safety: report-only by construction (it is the vulnerable state), never enabled, so it blocks nobody.
    Note: unlike ENT-01 this does not weaken an existing policy; it adds the look-alike. ConditionalAccessPolicy/Created.
#>
function Deploy-BtENT10D {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    New-BtCaPolicy -Context $Context -ScenarioId 'ENT-10D' -DisplayName 'BT365-ENT10D Block legacy authentication (stuck in report-only)' `
        -Why 'legacy-auth block policy that is report-only, so it enforces nothing' -Body @{
            state         = 'enabledForReportingButNotEnforced'
            conditions    = @{
                clientAppTypes = @('exchangeActiveSync', 'other')
                applications   = @{ includeApplications = @('All') }
                users          = @{ includeUsers = @('All') }
            }
            grantControls = @{ operator = 'OR'; builtInControls = @('block') }
        } | Out-Null
}
