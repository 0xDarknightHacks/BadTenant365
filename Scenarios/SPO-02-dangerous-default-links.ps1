<#
    Scenario SPO-02 - Dangerous default links
    Workload   : SharePoint / OneDrive
    Write path : SharePoint module (Set-BtSpoTenant: PnP on Linux/macOS, SPO on Windows)
    Risk       : High    Status: Ready
    Vulnerable state:
      "Anyone" links by default, edit rights by default, never expire, no guest expiry or reverification.
    Source checks: CIS.M365.7.2.7, 7.2.9-7.2.11, CISA.MS.SHAREPOINT.2.1, 2.2, 3.1-3.3

    Tenant settings: DefaultSharingLinkType=AnonymousAccess, DefaultLinkPermission=Edit,
    RequireAnonymousLinksExpireInDays=0 (no expiry), ExternalUserExpirationRequired=false,
    EmailAttestationRequired=false. Properties the tenant does not expose are skipped.
    The two Anyone-link settings are only applied when SharingCapability is already ExternalUserAndGuestSharing
    (otherwise SharePoint rejects them); SPO-01 is what opens sharing, so run it first (deploy order is by id).
    Prior values ledgered as SPOTenantSetting/Modified (existing handler).
    Overlap: SPO-01 also sets the first three; whichever runs second sees them as already set.
    Live: a write of 0 is accepted ("never expires"); a negative "not set" prior is written back as 0 by the revert
    handler, because only 0 or 1-730 are valid on write.
#>
function Deploy-BtSPO02 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $cur  = Get-BtSpoTenant
    $want = @{
        DefaultSharingLinkType            = 'AnonymousAccess'
        DefaultLinkPermission             = 'Edit'
        RequireAnonymousLinksExpireInDays = 0
        ExternalUserExpirationRequired    = $false
        EmailAttestationRequired          = $false
    }
    if ("$($cur.SharingCapability)" -ne 'ExternalUserAndGuestSharing') {
        Write-BtLog '[SPO-02] SharingCapability is not ExternalUserAndGuestSharing - skipping the Anyone-link settings (run SPO-01 first).' 'INFO'
        $want.Remove('DefaultSharingLinkType')
        $want.Remove('RequireAnonymousLinksExpireInDays')
    }
    $want = Get-BtPresentProps -Current $cur -Want $want -ScenarioId 'SPO-02' -Label 'SharePoint tenant'
    if ($want.Count -eq 0) { Write-BtLog '[SPO-02] No settings to change.' 'INFO'; return }

    Invoke-BtSettingChange -Context $Context -ScenarioId 'SPO-02' -ObjectType SPOTenantSetting -ObjectId 'Tenant' `
        -Current $cur -Desired $want `
        -Write { param($c) Set-BtSpoTenant -Settings $c } `
        -Label 'SharePoint tenant (default links, expiry)'
}
