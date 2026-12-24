<#
    Scenario MDO-02 - Unsafe allow lists
    Workload   : Defender for Office 365 / EOP
    Write path : Exchange Online PowerShell (Set-HostedContentFilterPolicy, Set-HostedConnectionFilterPolicy)
    Risk       : High    Status: Ready
    Vulnerable state:
      Allowed sender domains, allowed IPs and the connection-filter safe list.
    Source checks: CIS.M365.2.1.12-14, CISA.MS.SECURITYSUITE.6.2, 8.1, 8.2, ORCA.109, 114, 118.1, 118.3

    1. Default anti-spam policy: AllowedSenderDomains gets 'example.com' and AllowedSenders gets
       'bt365-allowed@example.com' (existing entries kept).
    2. Default connection filter: IPAllowList gets 192.0.2.10 (RFC 5737 documentation address, never routed)
       and EnableSafeList = true.
    Prior lists are ledgered (HostedContentFilterPolicy/Modified, HostedConnectionFilterPolicy/Modified, the
    latter is a NEW revert type) and restored on revert. Each part is a no-op when already present.
    Assumption to verify live: re-setting an empty list on revert is accepted by the cmdlets.
#>
function Deploy-BtMDO02 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $failed = @()

    try {
        $id  = 'Default'
        $cur = Get-HostedContentFilterPolicy -Identity $id -ErrorAction Stop
        $domains = @(@($cur.AllowedSenderDomains) | ForEach-Object { "$_" }) + 'example.com'
        $senders = @(@($cur.AllowedSenders)       | ForEach-Object { "$_" }) + 'bt365-allowed@example.com'
        Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-02' -ObjectType HostedContentFilterPolicy -ObjectId $id `
            -Current $cur -Desired @{ AllowedSenderDomains = @($domains | Select-Object -Unique); AllowedSenders = @($senders | Select-Object -Unique) } `
            -Write { param($c) Set-HostedContentFilterPolicy -Identity $id @c -ErrorAction Stop } `
            -Label "allowed senders/domains on '$id'"
    }
    catch { $failed += "allowed senders: $_"; Write-BtLog "[MDO-02] allowed senders failed: $_" 'ERROR' }

    try {
        $cid = 'Default'
        $cf  = Get-HostedConnectionFilterPolicy -Identity $cid -ErrorAction Stop
        $ips = @(@($cf.IPAllowList) | ForEach-Object { "$_" }) + '192.0.2.10'
        Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-02' -ObjectType HostedConnectionFilterPolicy -ObjectId $cid `
            -Current $cf -Desired @{ IPAllowList = @($ips | Select-Object -Unique); EnableSafeList = $true } `
            -Write { param($c) Set-HostedConnectionFilterPolicy -Identity $cid @c -ErrorAction Stop } `
            -Label "connection filter '$cid'"
    }
    catch { $failed += "connection filter: $_"; Write-BtLog "[MDO-02] connection filter failed: $_" 'ERROR' }

    if ($failed.Count -gt 0) { throw "MDO-02 partially failed: $($failed -join '; ')" }
}
