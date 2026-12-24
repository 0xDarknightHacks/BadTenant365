<#
    Scenario TMS-02 - Anonymous users join, start and skip lobby
    Workload   : Teams
    Write path : Teams PowerShell (Set-CsTeamsMeetingPolicy -Identity Global)
    Risk       : High    Status: Ready
    Vulnerable state:
      Lobby open to everyone including dial-in; anonymous users can start meetings.
    Source checks: CIS.M365.8.5.1-8.5.5, CISA.MS.TEAMS.1.2-1.5, MT.1042, 1045, 1046, 1047

    Global meeting policy: AllowAnonymousUsersToStartMeeting=true, AutoAdmittedUsers=Everyone,
    AllowPSTNUsersToBypassLobby=true, AllowAnonymousUsersToJoinMeeting=true (only if exposed). Properties the
    tenant does not expose are skipped. Prior values ledgered as CsTeamsMeetingPolicy/Modified
    (ObjectId = Global; handler added).
    PARTIAL: the tenant-wide "anonymous join" switch in the meeting configuration is not touched; it defaults
    to allowed. Users with a custom assigned meeting policy are unaffected.
#>
function Deploy-BtTMS02 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $id  = 'Global'
    $cur = Get-CsTeamsMeetingPolicy -Identity $id -ErrorAction Stop
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'TMS-02' -Label "Teams meeting policy '$id'" -Want @{
        AllowAnonymousUsersToStartMeeting = $true
        AutoAdmittedUsers                 = 'Everyone'
        AllowPSTNUsersToBypassLobby       = $true
        AllowAnonymousUsersToJoinMeeting  = $true
    }
    if ($want.Count -eq 0) { Write-BtLog '[TMS-02] No settings to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'TMS-02' -ObjectType CsTeamsMeetingPolicy -ObjectId $id `
        -Current $cur -Desired $want `
        -Write { param($c) Set-CsTeamsMeetingPolicy -Identity $id @c -ErrorAction Stop } `
        -Label "Teams meeting policy '$id' (lobby/anonymous)"
}
