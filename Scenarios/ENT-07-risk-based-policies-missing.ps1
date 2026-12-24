<#
    Scenario ENT-07 - Risk-based policies missing
    Workload   : Entra ID
    Write path : Graph (Conditional Access policies)
    Risk       : Medium    Status: Ready
    Licensing  : Business Premium=Yes (1 P2 user); E5=Yes
    Vulnerable state:
      No sign-in, user or agent risk policy.
    Source checks: CIS.M365.5.2.2.6, .7, .8, CISA.MS.AAD.2.1, 2.3, MT.1012, MT.1013, MT.1049, MT.1181, MT.1253

    Approach (weakness by removal): disable every ENABLED Conditional Access policy that conditions
    on sign-in risk or user risk. Prior state ledgered; revert re-enables. No-op if none enabled.
    Limit: agent-risk policies are not matched (condition property not confirmed).

    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT07 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $match = {
        $c = $_.Conditions
        $signIn = @($c.SignInRiskLevels | Where-Object { $_ })
        $user   = @($c.UserRiskLevels | Where-Object { $_ })
        [bool](($signIn.Count -gt 0) -or ($user.Count -gt 0))
    }

    Disable-BtCaPolicies -Context $Context -ScenarioId 'ENT-07' -Match $match -Reason 'risk-based policy'
}
