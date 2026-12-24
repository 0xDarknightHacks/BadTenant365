<#
    Scenario ENT-27 - Cross-tenant access trust misconfiguration
    Workload   : Entra ID
    Write path : Graph (policies/crossTenantAccessPolicy/default - PATCH, partial body)
    Risk       : High    Status: Ready (write path confirmed on Microsoft Learn)
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      The default cross-tenant access policy trusts MFA, compliant-device and hybrid-join claims
      from any external tenant.

    Sets inboundTrust.isMfaAccepted, isCompliantDeviceAccepted and isHybridAzureADJoinedDeviceAccepted
    to true on the DEFAULT configuration. Original values are ledgered (GraphResource/Modified) and
    PATCHed back on revert.
    PARTIAL: 'B2B invitations auto-redeemed without consent' is NOT implemented (that setting is not part
    of the default-configuration update documented for v1.0).
    Graph permission: Policy.ReadWrite.CrossTenantAccess (added to the Initialize-BadTenant365App checklist).
#>
function Deploy-BtENT27 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Set-BtGraphSetting -Context $Context -ScenarioId 'ENT-27' -Uri '/v1.0/policies/crossTenantAccessPolicy/default' `
        -Label 'crossTenantAccessPolicy default (inbound trust)' `
        -Desired @{ inboundTrust = @{ isMfaAccepted = $true; isCompliantDeviceAccepted = $true; isHybridAzureADJoinedDeviceAccepted = $true } }
}
