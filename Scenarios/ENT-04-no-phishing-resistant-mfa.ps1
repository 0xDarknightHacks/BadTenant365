<#
    Scenario ENT-04 - No phishing-resistant MFA
    Workload   : Entra ID
    Write path : Graph (Conditional Access policies)
    Risk       : Medium    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      No authentication strength (e.g. phishing-resistant MFA) is required for admins or users.
    Source checks: CIS.M365.5.2.2.5, CISA.MS.AAD.3.1, CISA.MS.AAD.3.6, ASD.ISM-1872

    Approach (weakness by removal): disable every ENABLED Conditional Access policy whose grant
    control uses an authentication strength. Prior state ledgered; revert re-enables.
    Security Defaults are NOT touched here (they do not use authentication strengths).
    No-op if no such policy is enabled.

    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT04 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $match = {
        $grant = $_.GrantControls
        # The SDK returns an AuthenticationStrength object with all-null properties when none is used,
        # so require an actual strength id.
        [bool]($grant -and $grant.AuthenticationStrength -and $grant.AuthenticationStrength.Id)
    }

    Disable-BtCaPolicies -Context $Context -ScenarioId 'ENT-04' -Match $match -Reason 'policy requiring an authentication strength'
}
