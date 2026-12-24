<#
    Scenario ENT-10B - Conditional Access policy that targets nobody   (split from ENT-10)
    Workload   : Entra ID    Write path : Graph (v1.0 identity/conditionalAccess/policies)
    Vulnerable state:
      A policy with an empty target: includeUsers = 'None', so it looks like protection but applies to no user.
    Safety: created DISABLED and never enabled (and it targets no one anyway). ConditionalAccessPolicy/Created.
    Assumption to verify live: the API accepts includeUsers = ['None'] together with a grant control.
#>
function Deploy-BtENT10B {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    New-BtCaPolicy -Context $Context -ScenarioId 'ENT-10B' -DisplayName 'BT365-ENT10B Policy with no target users (disabled)' `
        -Why 'includeUsers = None, nobody is in scope' -Body @{
            state         = 'disabled'
            conditions    = @{
                clientAppTypes = @('all')
                applications   = @{ includeApplications = @('All') }
                users          = @{ includeUsers = @('None') }
            }
            grantControls = @{ operator = 'OR'; builtInControls = @('mfa') }
        } | Out-Null
}
