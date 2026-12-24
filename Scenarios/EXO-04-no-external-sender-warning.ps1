<#
    Scenario EXO-04 - No external sender warning
    Workload   : Exchange Online
    Write path : Exchange Online PowerShell (Set-ExternalInOutlook)
    Risk       : Low    Status: Ready
    Vulnerable state:
      The "External" sender tag in Outlook is off.
    Source checks: CIS.M365.6.2.3, CISA.MS.EXO.7.1, ORCA.240

    Sets ExternalInOutlook.Enabled = false. Prior value ledgered as ExternalInOutlook/Modified; revert
    restores it (new RevertMap type + handler). No-op if already disabled.
#>
function Deploy-BtEXO04 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $cur = @(Get-ExternalInOutlook -ErrorAction Stop) | Select-Object -First 1
    Invoke-BtSettingChange -Context $Context -ScenarioId 'EXO-04' -ObjectType ExternalInOutlook -ObjectId 'Org' `
        -Current $cur -Desired @{ Enabled = $false } `
        -Write { param($c) Set-ExternalInOutlook @c -ErrorAction Stop } `
        -Label 'external sender tag in Outlook'
}
