<#
    Scenario ENT-11 - Users can register apps and create tenants
    Workload   : Entra ID
    Write path : Graph (policies/authorizationPolicy)
    Risk       : Medium    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Default user permissions left open: any user can register applications and create tenants.
    Source checks: CIS.M365.5.1.2.2, CIS.M365.5.1.2.3, CISA.MS.AAD.5.1, EIDSCA.AP10, EIDSCA.AP12, MT.1068, MT.1225, EIDSCA.AP15

    Sets defaultUserRolePermissions.allowedToCreateApps=true and allowedToCreateTenants=true.
    Prior values ledgered as GraphResource (PATCH back on revert). No-op if already true.
    Graph permission: Policy.ReadWrite.Authorization.
#>
function Deploy-BtENT11 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Set-BtGraphSetting -Context $Context -ScenarioId 'ENT-11' -Uri '/v1.0/policies/authorizationPolicy' `
        -Label 'authorizationPolicy (user app/tenant creation)' `
        -Desired @{ defaultUserRolePermissions = @{ allowedToCreateApps = $true; allowedToCreateTenants = $true } }
}
