# ENT-27 - Cross-tenant access trust misconfiguration  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-27-cross-tenant-access-trust-misconfiguration.ps1 (`Deploy-BtENT27`).
- Set-BtGraphSetting PATCH /v1.0/policies/crossTenantAccessPolicy/default {inboundTrust: isMfaAccepted, isCompliantDeviceAccepted, isHybridAzureADJoinedDeviceAccepted = true}. Confirmed on Microsoft Learn: PATCH, partial body, 204. GraphResource/Modified.
- PARTIAL: B2B auto-redemption/consent not implemented (not in the documented default update).
- Assumption to verify live: inboundTrust child property names (from the resource schema, not on the update page). Permission Policy.ReadWrite.CrossTenantAccess added to checklist.
