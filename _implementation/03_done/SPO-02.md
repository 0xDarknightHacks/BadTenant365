# SPO-02 - Dangerous default links  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/SPO-02-dangerous-default-links.ps1. Set-BtSpoTenant: DefaultSharingLinkType=AnonymousAccess, DefaultLinkPermission=Edit, RequireAnonymousLinksExpireInDays=0, ExternalUserExpirationRequired=false, EmailAttestationRequired=false (property-filtered). The two Anyone-link settings only when SharingCapability is already ExternalUserAndGuestSharing (SPO-01 opens that).
- SPOTenantSetting/Modified, existing handler. Overlaps SPO-01 (idempotent).
- Verify live: 0 = never expires for RequireAnonymousLinksExpireInDays; I could not read SPO-01's file name/value (no shell), so values were not copied from it.
