<#
    Scenario SPO-04 - Infected files downloadable
    Workload   : SharePoint / OneDrive
    Write path : SharePoint module (Set-BtSpoTenant)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      Files flagged as malware can still be downloaded.
    Source checks: CIS.M365.7.3.1

    Tenant setting DisallowInfectedFileDownload=false (the Microsoft default blocks it; the setting only
    takes effect when Defender for Office 365 Safe Attachments for SharePoint is on). Prior value ledgered as
    SPOTenantSetting/Modified (existing handler). No-op when already false.
#>
function Deploy-BtSPO04 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $cur  = Get-BtSpoTenant
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'SPO-04' -Label 'SharePoint tenant' -Want @{ DisallowInfectedFileDownload = $false }
    if ($want.Count -eq 0) { Write-BtLog '[SPO-04] Setting not exposed - nothing to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'SPO-04' -ObjectType SPOTenantSetting -ObjectId 'Tenant' `
        -Current $cur -Desired $want `
        -Write { param($c) Set-BtSpoTenant -Settings $c } `
        -Label 'SharePoint tenant (infected file download)'
}
