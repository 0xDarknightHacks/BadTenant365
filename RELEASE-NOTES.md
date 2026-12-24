# BadTenant365 1.1.0 - release notes

BadTenant365 deliberately misconfigures a disposable Microsoft 365 CDX demo tenant as a cyber range. Use it on lab tenants
only, never on production. The lab-tenant safety gate (`labTenantIds` allow-list, no verified custom domains) stays on for every write.

## What you get
- 70 catalogue entries: 68 working scenarios and 2 no-op parents (ENT-10, ENT-25).
- A per-run ledger and a central revert map, so a run can be undone with `Remove-BadTenant365Deployment`.
- Linux, macOS and Windows support (PnP.PowerShell for SharePoint on every OS).

## What has been proven (Business Premium tenant)
- **55 of 68** working scenarios were deployed, read back and reverted live (54 fully, MDO-10 partly). All five original references (ENT-01, EXO-01, PUR-01,
  SPO-01, TMS-01) are among them.
- **5** ran live against a tenant that was already vulnerable (ENT-12, EXO-04, ORG-05, SPO-04, TMS-04), so only their no-op path ran on BP. EXO-04, SPO-04 and TMS-04 were later proven on E5 by forcing the secure state first
  (EXO-04 run-20261224-182845-412, TMS-04 run-20261224-182957-288, SPO-04 run-20261224-212041-510). **ORG-05's write path has never run live on either tenant** (limitation 14).
- **7** are assertion-only by design (ENT-21, ENT-24, MDO-09, MDO-12, ORG-03, PUR-04, PUR-05): they report state and change nothing.
- **1** is a documented limitation (ENT-13).
- The full 70-scenario `-WhatIf` preview is clean (`WhatIf=70`, no `NotImplemented`, 0 failed, confirmed live on BP in run-20261224-224540-443) with the app scoped to the five
  least-privilege directory roles instead of Global Administrator.

## Limitations you should know before you run it
1. **E5 coverage (updated 2026-12-24).** 56 of 59 testable scenarios were deployed, confirmed by an independent read, reverted and
   confirmed back at baseline on an E5 tenant. EXO-04, SPO-04 and TMS-04 were already vulnerable there (nothing written), so each was then proven separately by forcing the secure
   state first (deploy, independent read, revert by run id, baseline confirmed, original restored): all three are CLEAN, which makes all 59. ENT-12 (security-group half only), ENT-17 (Authenticator context only), ENT-20 (4 of 10 rules) and MDO-10
   (no Teams ZAP) are partial for the reasons in STATUS.md.
2. **The catalogue IDs have gaps.** ENT-10C, ENT-26, MDO-11, ORG-01, ORG-04 and TMS-05 were removed in 1.1.0 because none had a viable automated write path
   (details in `CHANGELOG.md`); those IDs no longer exist, so `-ScenarioId ENT-26` is now an unknown-scenario error. ENT-04 to ENT-09 and ENT-15 are proven live.
3. **ENT-13 fails by design on both tested tenants.** The service accepts the change and then drops the legacy consent policy. The
   run ends `Failed` and the revert is exact. The cause is unconfirmed.
4. **MDO-09 and MDO-10 are partial.** MDO-09 cannot read priority-account tags from an app-only session (`Get-UserTag` does not exist,
   `Get-User -IsVIP` is unavailable) and reports "could not verify". MDO-10 cannot change the Teams ZAP setting; its other steps work.
5. **Preset security policies can silently blunt MDO-01 to MDO-07.** If the Standard or Strict preset security policy covers a
   recipient, it takes precedence over custom and default threat policies. The writes succeed and revert cleanly, but the weakness
   is not in effect for those recipients. An E5 test tenant had the Strict preset enabled. Check the preset security policies
   page first.
6. **Some scenarios do not weaken what already protects you.** PUR-03, PUR-05 and MDO-09 log a warning and leave existing label
   policies, enforcing retention policies and the Strict preset in place.
7. **Prerequisites and licences.** EXO-08 and SPO-05 need a generated, licensed company (new mailboxes can take up to about 40
   minutes). MDO-08 and ORG-05 need E5-class licensing to have any effect; ENT-25A/B need Entra ID P2; ENT-07, ENT-20 and ENT-21
   need at least one P2 user.
8. **Reads lag writes.** Conditional Access, `authorizationPolicy`, group and audit-log reads can lag a write by minutes, and the
   audit-log change itself can take up to 60 minutes to take effect service-side.
9. **Same cmdlet name in two sessions.** `Get-/Set-AdminAuditLogConfig` and `Get-User` exist in both the Exchange and the Compliance
   session; the Compliance copy misread the audit log and lacks `-IsVIP`. PUR-01, MDO-09 and EXO-08 now address the Exchange copy. A parse of every
   scenario, private and public file against the live sessions (1027 unqualified calls, 139 names) found no other name that resolves to two modules;
   the 11 names not loaded in that session (SharePoint SPO cmdlets and Windows certificate cmdlets) were checked separately: none is exported by any loaded or installed module or any connected session, and Learn places them in the SharePoint Online and PKI modules (Windows only, whose branches were not run on the Linux test host).
10. **SharePoint default link permission:** an unset tenant reads `None`, which cannot be written back, so the revert of SPO-01 and
    SPO-02 restores `View` (an accepted drift, proven live on E5; every other value is restored exactly).
11. **Company licensing (fixed before 1.0.0):** the E5 SKU `Microsoft_365_E5_(no_Teams)` is now in the preference list; verified live. For any other SKU
    name, pass `-LicenseSkuPartNumber` or set `licenseSkuPartNumber` in the config.
12. **Least privilege is not a hard boundary.** The app still holds the Graph permission `RoleManagement.ReadWrite.Directory`, so it
    could grant itself a directory role again. It is kept on purpose: ENT-19 needs it (no narrower application permission can create role
    assignments) and removing it would not close the gap, because `AppRoleAssignment.ReadWrite.All` (needed by ENT-23) can re-grant it. After the role change, EXO-02, MDO-02, TMS-02, SPO-03 and PUR-02 were re-run live at once, and ENT-04 to ENT-09, ENT-15 and a spot-check (EXO-02, MDO-02, PUR-01, PUR-02, SPO-01, TMS-01, TMS-02) passed later on BP under the scoped roles;
    the other BP scenarios were not re-run live under the scoped roles (E5 had its full pass under its own scoped roles). If a write fails with an authorisation error, check the role first.

13. **Company generator and mail-enabled groups (fixed before 1.0.0).** The generator reuses an existing group called "<Department> Team", but Graph cannot add members to a
    mail-enabled, distribution-list or dynamic group (Legal, Sales and Finance Team are such groups on the E5 tenant). It now skips them with a warning and uses a tool-owned
    group "BT365 <name>" instead. Verified live on E5 over six runs: 0 failed adds, every user in a group, every run reverted by id. A name held by a user in the Entra recycle
    bin (after an earlier revert without purge) is still skipped with a warning, so a re-used seed can create fewer users.
14. **ORG-05's write path has never run live.** The tenant setting was already off on both tested tenants, so only its no-op path ran (a live no-op on BP, a WhatIf on E5). It uses the same
    kind of tenant-setting write as proven scenarios, but it is not itself proven.
15. **Some halves are unproven because the tenants had nothing to change:** ENT-20's approval and expiration rules (already weak), ORG-02's shared-mailbox half (no shared mailboxes),
    ENT-12's Microsoft 365 group half (already open on E5). The SharePoint Online module flavour (Windows only) and the Windows certificate cmdlets were validated on Linux only.

## Changes in 1.1.0
- **Scope reduction:** the six catalogue entries that had no viable automated write path (ENT-10C, ENT-26, MDO-11, ORG-01, ORG-04, TMS-05) were removed entirely: their scenario stubs, YAML definitions and tickets are
  gone. This is a script-powered tool, and a step that can only be done by hand in an admin center does not belong in it. The catalogue is now 70 entries (68 working, 2 no-op parents) with nothing that reports `NotImplemented`.
  ENT-10 now points to ENT-10A, ENT-10B, ENT-10D and ENT-10E. No working scenario changed.

## Changes in 1.0.0
- SPO-04 write path and revert proven live on E5 (run-20261224-212041-510, `tools/verify-spo04.ps1`): secure state forced first, deploy changed `DisallowInfectedFileDownload` to false and the independent read confirmed it,
  the revert returned it to true (1 of 1 Reverted), and the original value was restored and confirmed. Nothing else in the product changed from 0.3.0-beta2 except the version (1.0.0, no prerelease label).

## Changes since 0.2.0
- `Remove-BadTenant365Deployment -Latest` now names the run it chose, lists the newer runs it skipped and asks for confirmation.
  (A deployment that changed nothing leaves no ledger entries, so `-Latest` used to fall through to an older run, once the company run.)
- PUR-01 and the audit-log revert handler use the Exchange cmdlet copy explicitly (the defect described in limitation 9).
- `docs/SETUP.md`: all 16 Graph permissions, the second-tenant procedure, a Known limitations section, and a note to keep the
  exported `.pfx` outside the module folder.
- Version 0.3.0 with prerelease label `beta1`.

## Changes since 0.3.0-beta1
- Revert of created Conditional Access policies, users, groups, directory objects, role assignments and activity-timeout policies now
  retries (new `Invoke-BtDeleteWithRetry`): a delete right after a create could answer 404 and leave an object behind.
- MDO-09 and EXO-08 call the Exchange copy of `Get-User` (see limitation 9).

## Changes since 0.3.0-beta1 (final closing batch)
- `New-BadTenant365Company` skips mail-enabled and dynamic groups and uses a tool-owned "BT365 <name>" group instead; group-membership adds retry on replication lag.
- ORG-04 closed as will-not-implement (later removed from the catalogue in 1.1.0 together with the other five; see "Changes in 1.1.0").
- New `tools/` folder with the regression harnesses used for this release.

## Release status
Closed: SPO-04 (`tools/verify-spo04.ps1`), the revert handlers for EXO-04, the OWA half of EXO-07 and TMS-04 (proven live on E5 by forcing the secure state first, `tools/verify-handlers.ps1`), the
cmdlet-collision audit (no collision, including the 11 SharePoint and certificate names), the group-membership retry and the mail-enabled-group fix (both confirmed live on E5),
the removal of the six unimplementable entries (1.1.0) and the test harnesses (now tracked in `tools/`: `verify-e5.ps1`, `verify-handlers.ps1`, `verify-spo04.ps1`, `test-company-membership.ps1`).
Nothing known blocks v1.1.0; the accepted limitations are the numbered list above. Optional and untested: the Windows-only branches
(SharePoint Online module flavour of the SharePoint wrappers, Windows certificate cmdlets in `Initialize-BadTenant365App`), which were validated on Linux only.
