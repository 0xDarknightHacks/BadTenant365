<#
    Scenario MDO-05 - Weak anti-phishing and impersonation
    Workload   : Defender for Office 365
    Write path : Exchange Online PowerShell (Set-AntiPhishPolicy on the default policy)
    Risk       : High    Status: Ready
    Vulnerable state:
      Spoof intelligence, impersonation protection and safety tips off.
    Source checks: CIS.M365.2.1.7, CISA.MS.SECURITYSUITE.2.1-2.4, ORCA.111, 112, 115, 116, 119, 123, 143, 180, 220-224, 228-230, 241

    'Office365 AntiPhish Default': EnableSpoofIntelligence, EnableMailboxIntelligenceProtection,
    EnableOrganizationDomainsProtection, EnableTargetedUserProtection, EnableTargetedDomainsProtection,
    EnableFirstContactSafetyTips, EnableSimilarUsersSafetyTips, EnableSimilarDomainsSafetyTips,
    EnableUnusualCharactersSafetyTips, EnableViaTag, EnableUnauthenticatedSender all false; PhishThresholdLevel 1.
    Properties the tenant does not expose (licence dependent) are skipped. Prior values ledgered as
    AntiPhishPolicy/Modified (revert handler added).
    PARTIAL: the "trusted senders added" part (ImpersonationProtection exclusions / TrustedSenders) is not set.
#>
function Deploy-BtMDO05 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $id  = 'Office365 AntiPhish Default'
    $cur = Get-AntiPhishPolicy -Identity $id -ErrorAction Stop
    $want = Get-BtPresentProps -Current $cur -ScenarioId 'MDO-05' -Label "anti-phish policy '$id'" -Want @{
        EnableSpoofIntelligence               = $false
        EnableMailboxIntelligenceProtection   = $false
        EnableOrganizationDomainsProtection   = $false
        EnableTargetedUserProtection          = $false
        EnableTargetedDomainsProtection       = $false
        EnableFirstContactSafetyTips          = $false
        EnableSimilarUsersSafetyTips          = $false
        EnableSimilarDomainsSafetyTips        = $false
        EnableUnusualCharactersSafetyTips     = $false
        EnableViaTag                          = $false
        EnableUnauthenticatedSender           = $false
        PhishThresholdLevel                   = 1
    }
    if ($want.Count -eq 0) { Write-BtLog '[MDO-05] No settings to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-05' -ObjectType AntiPhishPolicy -ObjectId $id `
        -Current $cur -Desired $want `
        -Write { param($c) Set-AntiPhishPolicy -Identity $id @c -ErrorAction Stop } `
        -Label "anti-phish policy '$id'"
}
