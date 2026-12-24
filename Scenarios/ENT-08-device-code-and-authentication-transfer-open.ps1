<#
    Scenario ENT-08 - Device code and authentication transfer open
    Workload   : Entra ID
    Write path : Graph (Conditional Access policies)
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Neither the device code flow nor authentication transfer is blocked.
    Source checks: CIS.M365.5.2.2.12, CIS.M365.5.2.2.17, MT.1052

    Approach (weakness by removal): disable every ENABLED Conditional Access policy whose conditions
    target authentication flows (deviceCodeFlow / authenticationTransfer) and whose grant is block.
    Prior state ledgered; revert re-enables. No-op if none enabled.

    Assumption to verify live: Conditions.AuthenticationFlows.TransferMethods is exposed by the SDK
    object (string such as 'deviceCodeFlow,authenticationTransfer').
    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT08 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $match = {
        $flows = $_.Conditions.AuthenticationFlows
        $methods = if ($flows) { "$($flows.TransferMethods)" } else { '' }
        $blocks = $_.GrantControls -and (@($_.GrantControls.BuiltInControls) -contains 'block')
        [bool]($blocks -and ($methods -match 'deviceCodeFlow|authenticationTransfer'))
    }

    Disable-BtCaPolicies -Context $Context -ScenarioId 'ENT-08' -Match $match -Reason 'policy blocking device code / authentication transfer'
}
