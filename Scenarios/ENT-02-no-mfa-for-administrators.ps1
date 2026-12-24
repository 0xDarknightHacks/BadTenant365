<#
    Scenario ENT-02 - No MFA for administrators
    Workload   : Entra ID
    Write path : Graph (Conditional Access policies, Security Defaults)
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      No policy requires MFA for admin roles or Azure management.
    Source checks: CIS.M365.5.2.2.1, MT.1006, MT.1008, DISA.V-270233

    Approach (weakness by removal):
      1. Disable every ENABLED Conditional Access policy that requires MFA (or an authentication
         strength) AND covers administrators: it includes directory roles, or all users, or the
         Azure management app (797f4846-ba00-4fd7-ba43-dac1f8f63013).
      2. Turn Security Defaults off (they enforce admin MFA).
      Prior state of each is ledgered; revert re-enables the policies and Security Defaults.
      If the tenant has none of these, the scenario is a no-op ("already vulnerable").

    Limits: policies that target admins only through GROUPS are not resolved and are left alone.
    Side effect: turning Security Defaults off also removes tenant-wide user MFA (overlaps ENT-01/ENT-03).
    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT02 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $match = {
        $c     = $_.Conditions
        $grant = $_.GrantControls
        $roles = @($c.Users.IncludeRoles | Where-Object { $_ })
        $users = @($c.Users.IncludeUsers | Where-Object { $_ })
        $apps  = @($c.Applications.IncludeApplications | Where-Object { $_ })
        $needsMfa = $grant -and ((@($grant.BuiltInControls) -contains 'mfa') -or ($grant.AuthenticationStrength -and $grant.AuthenticationStrength.Id))
        $covers = ($roles.Count -gt 0) -or ($users -contains 'All') -or ($apps -contains '797f4846-ba00-4fd7-ba43-dac1f8f63013')
        [bool]($needsMfa -and $covers)
    }

    Disable-BtCaPolicies -Context $Context -ScenarioId 'ENT-02' -Match $match -Reason 'MFA policy covering administrators'
    Disable-BtSecurityDefaults -Context $Context -ScenarioId 'ENT-02' -Reason 'Security Defaults enforce admin MFA'
}
