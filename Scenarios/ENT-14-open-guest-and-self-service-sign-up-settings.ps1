<#
    Scenario ENT-14 - Open guest and self-service sign-up settings
    Workload   : Entra ID
    Write path : Graph (policies/authorizationPolicy)
    Risk       : Medium    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Anyone invites guests from any domain; guests read the directory.
    Source checks: CIS.M365.5.1.6.1-3, CISA.MS.AAD.8.1-3, EIDSCA.AP04-AP07, AP14, ST08, ST09, MT.1282, MT.1288

    Sets on authorizationPolicy: allowInvitesFrom='everyone'; guestUserRoleId = the "same access as
    members" role (a0b1b346-4d3e-4e8b-98f8-753987be4970); allowEmailVerifiedUsersToJoinOrganization=true;
    allowedToSignUpEmailBasedSubscriptions=true. Prior values ledgered (GraphResource).
    PARTIAL: B2B collaboration domain allow/deny lists and self-service sign-up user flows are not touched.
    Graph permission: Policy.ReadWrite.Authorization.
#>
function Deploy-BtENT14 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Set-BtGraphSetting -Context $Context -ScenarioId 'ENT-14' -Uri '/v1.0/policies/authorizationPolicy' `
        -Label 'authorizationPolicy (guest and sign-up settings)' `
        -Desired @{
            allowInvitesFrom                         = 'everyone'
            guestUserRoleId                          = 'a0b1b346-4d3e-4e8b-98f8-753987be4970'
            allowEmailVerifiedUsersToJoinOrganization = $true
            allowedToSignUpEmailBasedSubscriptions   = $true
        }
}
