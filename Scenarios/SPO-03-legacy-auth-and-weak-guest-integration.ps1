<#
    Scenario SPO-03 - Legacy auth and weak guest integration
    Workload   : SharePoint / OneDrive
    Write path : SharePoint module (Set-BtSpoTenant)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      Legacy authentication protocols on; Microsoft Entra B2B integration off.
    Source checks: CIS.M365.7.2.1, 7.2.2

    Tenant settings: LegacyAuthProtocolsEnabled=true, EnableAzureADB2BIntegration=false. Properties the tenant
    does not expose (EnableAzureADB2BIntegration is deprecated on newer tenants) are skipped with an INFO line.
    Prior values ledgered as SPOTenantSetting/Modified (existing handler).
#>
function Deploy-BtSPO03 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $cur  = Get-BtSpoTenant
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'SPO-03' -Label 'SharePoint tenant' -Want @{
        LegacyAuthProtocolsEnabled  = $true
        EnableAzureADB2BIntegration = $false
    }
    if ($want.Count -eq 0) { Write-BtLog '[SPO-03] No settings to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'SPO-03' -ObjectType SPOTenantSetting -ObjectId 'Tenant' `
        -Current $cur -Desired $want `
        -Write { param($c) Set-BtSpoTenant -Settings $c } `
        -Label 'SharePoint tenant (legacy auth, B2B integration)'
}
