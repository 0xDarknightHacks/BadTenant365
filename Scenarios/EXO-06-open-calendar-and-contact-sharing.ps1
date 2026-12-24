<#
    Scenario EXO-06 - Open calendar and contact sharing
    Workload   : Exchange Online
    Write path : Exchange Online PowerShell (Set-SharingPolicy)
    Risk       : Low    Status: Ready
    Vulnerable state:
      The default sharing policy shares calendar details and contacts with every domain.
    Source checks: CIS.M365.1.3.3, CISA.MS.EXO.6.1, 6.2

    Sets the DEFAULT sharing policy's Domains to '*:CalendarSharingFreeBusyDetail,ContactsSharing'.
    The original Domains list is ledgered (SharingPolicy/Modified, ObjectId = policy name) and restored on
    revert. Note it REPLACES the list, so any existing per-domain entries are only returned by revert.
    Assumption to verify live: Exchange normalises the stored string (spacing), so a re-run may rewrite it.
#>
function Deploy-BtEXO06 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $pol = @(Get-SharingPolicy -ErrorAction Stop | Where-Object { $_.Default }) | Select-Object -First 1
    if (-not $pol) { throw 'No default sharing policy found.' }
    $id = "$($pol.Name)"

    Invoke-BtSettingChange -Context $Context -ScenarioId 'EXO-06' -ObjectType SharingPolicy -ObjectId $id `
        -Current $pol -Desired @{ Domains = @('*:CalendarSharingFreeBusyDetail,ContactsSharing') } `
        -Write { param($c) Set-SharingPolicy -Identity $id @c -ErrorAction Stop } `
        -Label "sharing policy '$id'"
}
