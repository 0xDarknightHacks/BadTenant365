<#
    Scenario MDO-01 - Weak anti-spam policy
    Workload   : Defender for Office 365 / EOP
    Write path : Exchange Online PowerShell (Set-HostedContentFilterPolicy -Identity Default)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      High bulk threshold, spam delivered to the inbox, short quarantine retention, no zero-hour auto purge.
    Source checks: CIS.M365.2.1.6, CISA.MS.SECURITYSUITE.6.1, ORCA.100-107, 120.1, 120.3, 121, 139-142, 231, 244

    Weakens the DEFAULT anti-spam policy: BulkThreshold 9, SpamAction/HighConfidenceSpamAction/PhishSpamAction
    AddXHeader (delivered, not quarantined), QuarantineRetentionPeriod 15, SpamZapEnabled/PhishZapEnabled off.
    Properties the tenant does not expose are skipped. Prior values ledgered as
    HostedContentFilterPolicy/Modified (revert handler added).
    AddXHeaderValue is set too (live run: the service rejects AddXHeader without it); its prior value is
    ledgered and restored with the rest.
    PARTIAL: HighConfidencePhishAction cannot be set to deliver (Quarantine/Redirect/Delete only) and is left
    alone. Custom or preset policies take precedence over Default for users they cover.
#>
function Deploy-BtMDO01 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $id  = 'Default'
    $cur = Get-HostedContentFilterPolicy -Identity $id -ErrorAction Stop
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'MDO-01' -Label "anti-spam policy '$id'" -Want @{
        BulkThreshold               = 9
        SpamAction                  = 'AddXHeader'
        HighConfidenceSpamAction    = 'AddXHeader'
        PhishSpamAction             = 'AddXHeader'
        AddXHeaderValue             = 'BT365-suspected-spam'   # required whenever an action is AddXHeader
        QuarantineRetentionPeriod   = 15
        SpamZapEnabled              = $false
        PhishZapEnabled             = $false
    }
    if ($want.Count -eq 0) { Write-BtLog '[MDO-01] No settings to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-01' -ObjectType HostedContentFilterPolicy -ObjectId $id `
        -Current $cur -Desired $want `
        -Write { param($c) Set-HostedContentFilterPolicy -Identity $id @c -ErrorAction Stop } `
        -Label "anti-spam policy '$id'"
}
