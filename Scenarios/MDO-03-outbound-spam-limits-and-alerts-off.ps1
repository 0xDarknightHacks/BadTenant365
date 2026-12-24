<#
    Scenario MDO-03 - Outbound spam limits and alerts off
    Workload   : Defender for Office 365 / EOP
    Write path : Exchange Online PowerShell (Set-HostedOutboundSpamFilterPolicy -Identity Default)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      No effective send limits, no blocking, no admin notification, auto-forwarding open.
    Source checks: CIS.M365.2.1.15, ORCA.103

    Default outbound spam policy: recipient limits raised to the maximum (10000), action when threshold
    reached = Alert (no block), NotifyOutboundSpam off, BccSuspiciousOutboundMail off, AutoForwardingMode On.
    Properties the tenant does not expose are skipped. Prior values ledgered as
    HostedOutboundSpamFilterPolicy/Modified (handler already existed).
#>
function Deploy-BtMDO03 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $id  = 'Default'
    $cur = Get-HostedOutboundSpamFilterPolicy -Identity $id -ErrorAction Stop
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'MDO-03' -Label "outbound spam policy '$id'" -Want @{
        RecipientLimitExternalPerHour = 10000
        RecipientLimitInternalPerHour = 10000
        RecipientLimitPerDay          = 10000
        ActionWhenThresholdReached    = 'Alert'
        NotifyOutboundSpam            = $false
        BccSuspiciousOutboundMail     = $false
        AutoForwardingMode            = 'On'
    }
    if ($want.Count -eq 0) { Write-BtLog '[MDO-03] No settings to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-03' -ObjectType HostedOutboundSpamFilterPolicy -ObjectId $id `
        -Current $cur -Desired $want `
        -Write { param($c) Set-HostedOutboundSpamFilterPolicy -Identity $id @c -ErrorAction Stop } `
        -Label "outbound spam policy '$id'"
}
