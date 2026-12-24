<#
    Scenario ENT-05 - No device-based access control
    Workload   : Entra ID
    Write path : Graph (Conditional Access policies)
    Risk       : Medium    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Op note    : Policy only; no device needed
    Vulnerable state:
      No compliant-device grant for apps, registration or unknown platforms.
    Source checks: CIS.M365.5.2.2.9, CIS.M365.5.2.2.10, CISA.MS.AAD.3.7, CISA.MS.AAD.3.8, MT.1001, MT.1011, MT.1014, MT.1015

    Approach (weakness by removal): disable every ENABLED Conditional Access policy that
      - grants only on a compliant / hybrid-joined device or approved/compliant app, or
      - blocks the 'unknown' device platform.
    Prior state ledgered; revert re-enables. No-op if the tenant has no such policy.

    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT05 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $match = {
        $c        = $_.Conditions
        $grant    = $_.GrantControls
        $controls = @($grant.BuiltInControls)
        $deviceGrant = $grant -and (
            ($controls -contains 'compliantDevice') -or ($controls -contains 'domainJoinedDevice') -or
            ($controls -contains 'approvedApplication') -or ($controls -contains 'compliantApplication'))
        $platforms = @($c.Platforms.IncludePlatforms | Where-Object { $_ })
        $blocksUnknown = $grant -and ($controls -contains 'block') -and ($platforms -contains 'unknownFutureValue')
        [bool]($deviceGrant -or $blocksUnknown)
    }

    Disable-BtCaPolicies -Context $Context -ScenarioId 'ENT-05' -Match $match -Reason 'device-based access policy'
}
