<#
    Scenario TMS-04 - Channel email and third-party storage on
    Workload   : Teams
    Write path : Teams PowerShell (Set-CsTeamsClientConfiguration -Identity Global)
    Risk       : Low    Status: Ready
    Vulnerable state:
      Email-to-channel and consumer cloud storage enabled.
    Source checks: CIS.M365.8.1.1, 8.1.2, CISA.MS.TEAMS.4.1

    Client configuration: AllowEmailIntoChannel, AllowDropBox, AllowBox, AllowGoogleDrive, AllowShareFile and
    AllowEgnyte all true. Properties the tenant does not expose are skipped. Prior values ledgered as
    CsTeamsClientConfiguration/Modified (ObjectId = Global; handler added).
#>
function Deploy-BtTMS04 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $id  = 'Global'
    $cur = Get-CsTeamsClientConfiguration -Identity $id -ErrorAction Stop
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'TMS-04' -Label 'Teams client configuration' -Want @{
        AllowEmailIntoChannel = $true
        AllowDropBox          = $true
        AllowBox              = $true
        AllowGoogleDrive      = $true
        AllowShareFile        = $true
        AllowEgnyte           = $true
    }
    if ($want.Count -eq 0) { Write-BtLog '[TMS-04] No settings to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'TMS-04' -ObjectType CsTeamsClientConfiguration -ObjectId $id `
        -Current $cur -Desired $want `
        -Write { param($c) Set-CsTeamsClientConfiguration -Identity $id @c -ErrorAction Stop } `
        -Label 'Teams client configuration (channel email, storage)'
}
