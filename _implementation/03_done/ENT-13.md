# ENT-13 - Open user consent  [DOCUMENTED TENANT LIMITATION - works as designed, fails in this tenant]

> Status (2026-12-23): NOT plain "done". The scenario is implemented and its write is accepted, but in the validation
> tenant (Business Premium, CDX) the service drops 'ManagePermissionGrantsForSelf.microsoft-user-default-legacy' after the
> PATCH, so the run ends Failed there by design (the scenario re-reads and throws honestly). The cause is unproven (best
> guess: the tenant enforces Microsoft's recommended consent setting itself). The adminConsentRequestPolicy half was already
> off. Treat ENT-13 as untested-in-a-tenant-that-accepts-legacy until another tenant (e.g. the E5 one) confirms it.

## E5 tenant result (2026-12-23, run-20261223-182746-331, tenant <E5-TENANT-ID>, Microsoft 365 E5)
Same as the Business Premium tenant: identical starting state (recommended + allow-consent-apps), the PATCH is accepted, the
service drops 'microsoft-user-default-legacy' (still missing 60 s later) and the scenario ends Failed by design. Revert restored
the exact prior assignment. So the failure is NOT specific to Business Premium. Cause still unknown (two tenants now).
Status stays: documented tenant/service limitation, not plain done.

## Outcome
- File: Scenarios/ENT-13-open-user-consent.ps1 (`Deploy-BtENT13`).
- (1) authorizationPolicy defaultUserRolePermissions.permissionGrantPoliciesAssigned := existing entries minus 'ManagePermissionGrantsForSelf.*' plus 'ManagePermissionGrantsForSelf.microsoft-user-default-legacy'; then it re-reads for ~80 s and throws if the legacy id was not kept. (2) adminConsentRequestPolicy.isEnabled=false. Both GraphResource/Modified; no RevertMap change.
- PARTIAL: group-owner consent not changed (write path unconfirmed).
- Permission: step 2 needs Graph `Policy.ReadWrite.ConsentRequest` (now in the Initialize-BadTenant365App checklist).
- Live reads (operator): consent was on Microsoft's recommended setting; the 'legacy' policy exists in the tenant but is not kept.
