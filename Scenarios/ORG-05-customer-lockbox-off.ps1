<#
    Scenario ORG-05 - Customer Lockbox off
    Workload   : Exchange Online / org-wide
    Write path : Exchange Online PowerShell (Set-OrganizationConfig -CustomerLockBoxEnabled)
    Risk       : Low    Status: Ready    Licensing: Business Premium=No, E5=Yes
    Vulnerable state:
      Customer Lockbox disabled.
    Source checks: CIS.M365.1.3.6

    Sets OrganizationConfig.CustomerLockBoxEnabled = false. Prior value ledgered as OrganizationConfig/Modified
    (existing handler). No-op when already off; a tenant that does not expose the property (no licence) logs INFO.
#>
function Deploy-BtORG05 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $cur  = Get-OrganizationConfig -ErrorAction Stop
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'ORG-05' -Label 'organization config' -Want @{ CustomerLockBoxEnabled = $false }
    if ($want.Count -eq 0) { Write-BtLog '[ORG-05] Customer Lockbox setting not exposed (licence?) - nothing to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'ORG-05' -ObjectType OrganizationConfig -ObjectId 'Org' `
        -Current $cur -Desired $want `
        -Write { param($c) Set-OrganizationConfig @c -ErrorAction Stop } `
        -Label 'organization config (Customer Lockbox)'
}
