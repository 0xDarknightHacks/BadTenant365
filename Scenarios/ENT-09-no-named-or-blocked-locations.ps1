<#
    Scenario ENT-09 - No named or blocked locations
    Workload   : Entra ID
    Write path : Graph (Conditional Access policies)
    Risk       : Low    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      No trusted locations and no geo-blocking.
    Source checks: CIS.M365.5.2.2.14, CIS.M365.5.2.2.15

    Approach (weakness by removal): disable every ENABLED Conditional Access policy that references
    named locations (include or exclude), i.e. location-based blocks and trusted-location exemptions.
    Prior state ledgered; revert re-enables. No-op if none enabled.

    PARTIAL BY DESIGN: the named locations themselves are NOT deleted (deleting them cannot be
    reverted safely). A check that only looks for the existence of named locations may still pass.
    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT09 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $match = {
        $loc = $_.Conditions.Locations
        $inc = @($loc.IncludeLocations | Where-Object { $_ })
        $exc = @($loc.ExcludeLocations | Where-Object { $_ })
        [bool](($inc.Count -gt 0) -or ($exc.Count -gt 0))
    }

    Disable-BtCaPolicies -Context $Context -ScenarioId 'ENT-09' -Match $match -Reason 'location-based policy'
}
