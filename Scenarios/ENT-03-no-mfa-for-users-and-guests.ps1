<#
    Scenario ENT-03 - No MFA for users and guests
    Workload   : Entra ID
    Write path : Graph (Conditional Access policies, Security Defaults)
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      No all-users, all-apps MFA policy; guests not covered.
    Source checks: CIS.M365.5.2.2.2, CISA.MS.AAD.3.2, ASD.ISM-1504, MT.1003, MT.1004, MT.1007, MT.1016, MT.1259, DISA.V-267341

    Approach (weakness by removal):
      1. Disable every ENABLED Conditional Access policy that requires MFA (or an authentication
         strength) for all users, or for guests/external users.
      2. Turn Security Defaults off (they enforce MFA registration/use for everyone).
      Prior state ledgered; revert re-enables. No-op if the tenant already lacks such policies.

    Limits: policies that target users only through GROUPS are not resolved and are left alone.
    Side effect: Security Defaults off also removes admin MFA (overlaps ENT-01/ENT-02).
    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT03 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $match = {
        $c      = $_.Conditions
        $grant  = $_.GrantControls
        $users  = @($c.Users.IncludeUsers | Where-Object { $_ })
        $needsMfa = $grant -and ((@($grant.BuiltInControls) -contains 'mfa') -or ($grant.AuthenticationStrength -and $grant.AuthenticationStrength.Id))
        # The SDK always returns an IncludeGuestsOrExternalUsers object (all properties null when unused),
        # so test its contents, not the object itself.
        $g = $c.Users.IncludeGuestsOrExternalUsers
        $guests = [bool]($g -and ($g.GuestOrExternalUserTypes -or $g.ExternalTenants.MembershipKind))
        $covers = ($users -contains 'All') -or $guests
        [bool]($needsMfa -and $covers)
    }

    Disable-BtCaPolicies -Context $Context -ScenarioId 'ENT-03' -Match $match -Reason 'MFA policy covering all users or guests'
    Disable-BtSecurityDefaults -Context $Context -ScenarioId 'ENT-03' -Reason 'Security Defaults enforce MFA for all users'
}
