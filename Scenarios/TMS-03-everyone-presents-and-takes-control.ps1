<#
    Scenario TMS-03 - Everyone presents and takes control
    Workload   : Teams
    Write path : Teams PowerShell (Set-CsTeamsMeetingPolicy -Identity Global)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      Everyone can present; external participants can give/request control; external chat allowed; auto recording on.
    Source checks: CIS.M365.8.5.6-8.5.9, CISA.MS.TEAMS.1.1, 1.6, 1.7, MT.1037, MT.1048

    Global meeting policy: DesignatedPresenterRoleMode=EveryoneUserOverride, AllowExternalParticipantGiveRequestControl=true,
    AllowParticipantGiveRequestControl=true, AllowExternalNonTrustedMeetingChat=true, AllowCloudRecording=true,
    AutoRecording=Enabled. Properties the tenant does not expose are skipped. Prior values ledgered as
    CsTeamsMeetingPolicy/Modified (handler shared with TMS-02).
    Assumption to verify live: AutoRecording accepts 'Enabled' on this module version.
#>
function Deploy-BtTMS03 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $id  = 'Global'
    $cur = Get-CsTeamsMeetingPolicy -Identity $id -ErrorAction Stop
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'TMS-03' -Label "Teams meeting policy '$id'" -Want @{
        DesignatedPresenterRoleMode              = 'EveryoneUserOverride'
        AllowExternalParticipantGiveRequestControl = $true
        AllowParticipantGiveRequestControl       = $true
        AllowExternalNonTrustedMeetingChat       = $true
        AllowCloudRecording                      = $true
        AutoRecording                            = 'Enabled'
    }
    if ($want.Count -eq 0) { Write-BtLog '[TMS-03] No settings to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'TMS-03' -ObjectType CsTeamsMeetingPolicy -ObjectId $id `
        -Current $cur -Desired $want `
        -Write { param($c) Set-CsTeamsMeetingPolicy -Identity $id @c -ErrorAction Stop } `
        -Label "Teams meeting policy '$id' (presenters/control/recording)"
}
