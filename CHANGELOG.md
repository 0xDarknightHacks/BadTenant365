# Changelog

All notable changes to BadTenant365 are recorded here.

## [1.1.0] - 2026-12-24

- **Removed six catalogue entries entirely:** ENT-10C, ENT-26, MDO-11, ORG-01, ORG-04 and TMS-05. This is a script-powered tool, and none of the six had a viable automated write path, so they were stubs that only ever reported `NotImplemented`. Their scenario files, YAML definitions and tickets are deleted; this entry is the historical record of why:
  - ENT-10C: the service refuses to create any new Conditional Access policy using the retired "Require approved app" control, even disabled (live-tested twice).
  - ENT-26: needs real third-party identity providers to federate against.
  - MDO-11: system alert policies cannot be disabled programmatically.
  - ORG-01: no documented write API for those org-wide admin-center settings.
  - ORG-04: Microsoft Learn documents third-party storage in Microsoft 365 on the web only as an admin center toggle, with no programmatic path (it is on by default).
  - TMS-05: the only cmdlet is documented "do not use outside the Teams admin center".
- Catalogue is now **70 entries**: 68 working scenarios and 2 no-op parents (ENT-10, ENT-25), and none closed. A full `-All -WhatIf` preview reports no `NotImplemented`.
- ENT-10 (the no-op parent) now points to ENT-10A, ENT-10B, ENT-10D and ENT-10E.
- Version 1.1.0 (minor): a scope change, not a bugfix. The IDs above no longer exist, so `-ScenarioId` with any of them is now an unknown-scenario error instead of `NotImplemented`. No working scenario changed.

## [1.0.0] - 2026-12-24

- **SPO-04 proven live (E5, run-20261224-212041-510, `tools/verify-spo04.ps1`):** secure state forced first, deploy set `DisallowInfectedFileDownload` to false (independent read confirmed), revert returned it to true (1 of 1 Reverted), original restored. Its write path had never run live before (both tenants were already vulnerable). ORG-05 is now the only working scenario whose write path has never run live.
- Version 1.0.0, prerelease label removed. No change to the module code (`Public/`, `Private/`, `Scenarios/`) since 0.3.0-beta2; the company-generator fix and the ORG-04 closure listed under 0.3.0-beta2's closing batch were already in beta2. What changed in 1.0.0 outside the module: the new `tools/verify-spo04.ps1`; the four `tools/` scripts that guard on the E5 tenant (`verify-e5.ps1`, `verify-handlers.ps1`, `test-company-membership.ps1`, `verify-spo04.ps1`) now read the lab tenant id from the git-ignored `./config-e5.json` instead of carrying it in the file, and tenant identifiers were scrubbed from `_implementation/` before the first push; `LICENSE` (MIT), `SECURITY.md`, `.gitattributes` and the README status, prerequisites and licence sections were added. Final accepted limitations: `RELEASE-NOTES.md`.

## [0.3.0-beta2] - 2026-12-24

- **Fixed: company licensing on E5.** `New-BadTenant365Company -AssignLicense` now finds the E5 SKU `Microsoft_365_E5_(no_Teams)` (added to `licenseSkuPreference` in `data/CompanyProfile.json`). Verified live on E5: 2 users created, both licensed, reverted by run id.
- **Fixed: group membership right after group creation.** The live licence test showed one department-group membership failing with "does not exist" (replication lag); adding a member now retries with backoff. Confirmed live on E5 across six provisioning runs: the retry fired once in each and every retried add then succeeded.
- **Permission review:** `RoleManagement.ReadWrite.Directory` is kept on both apps. ENT-19 (Global Administrator assignments) needs it and Microsoft Learn lists no narrower application permission for creating role assignments. Removing it would not close the gap, because `AppRoleAssignment.ReadWrite.All` (ENT-23) lets the app grant itself Graph app roles.

### Final closing batch (2026-12-24)
- **Fixed: company generator and mail-enabled groups.** `New-BadTenant365Company` reused existing "<Department> Team" groups, and Graph cannot add members to mail-enabled, distribution-list or dynamic groups (Legal, Sales and Finance Team on the E5 tenant), so those users ended up in no group. Such groups are now skipped with a warning and a tool-owned group "BT365 <name>" is used instead (new private helper `Test-BtGroupMembersWritable`). Verified live on E5 over six runs: 0 failed adds, the skip fired 7 times, every created user was in a group, every run reverted by run id with nothing left behind. One run created 3 users instead of 4 because a name was held by a recycle-bin user (documented behaviour).
- **Group-membership retry confirmed live** (the lag retry fired in all twelve E5 provisioning runs of this batch and the previous one, and every retried add succeeded).
- **Revert handlers proven live (E5, secure state forced first):** `ExternalInOutlook` (EXO-04), `OwaMailboxPolicy` (EXO-07, OWA half) and `CsTeamsClientConfiguration` (TMS-04).
- **ORG-04 closed as will-not-implement:** Microsoft Learn documents only an admin center toggle for third-party storage in Microsoft 365 on the web. The stub throws `NotImplementedException`; the full preview is now 70 previews, 6 `NotImplemented`.
- **Cmdlet-collision audit complete:** every scenario, private and public file was parsed (1027 unqualified call sites, 139 names resolved against the live sessions) and no name resolves to two modules beyond the three already fixed; the 11 SharePoint and Windows certificate names that were not loaded were checked against every loaded and installed module and found in none.
- **New `tools/` folder:** `verify-e5.ps1` (baseline-verified scenario test), `verify-handlers.ps1` (revert-handler proof) and `test-company-membership.ps1` (generator regression test). Run them from the module folder.

### Baseline-verified pass on both tenants (2026-12-24)
- **E5 is now broadly proven.** 56 of 59 testable scenarios were deployed, confirmed by an independent read, reverted and confirmed back at baseline on the E5 tenant: all 29 Entra scenarios and 27 of 30 in
  Exchange, Defender for Office 365, Organisation, Purview, SharePoint and Teams. EXO-04, SPO-04 and TMS-04 were already vulnerable on E5 (the tool correctly changed nothing). Details and run ids: `_implementation/STATUS.md`.
- **Business Premium:** ENT-04 to ENT-09 and ENT-15 are now proven live (they were preview-only), plus a clean spot-check of EXO-02, MDO-02, PUR-01, PUR-02, SPO-01, TMS-01 and TMS-02. ORG-04 was later closed as will-not-implement (no documented programmatic path).
- **Fixed: `Get-User` collision.** MDO-09 and EXO-08 called `Get-User`, which exists in both the Exchange and the Compliance session; the unqualified call used the Compliance copy (no `-IsVIP`, one user fewer). Both now call the Exchange copy through `Get-BtExoModuleName`. A later full audit (see the closing batch above) found no other collision.
- **Fixed: deleting an object right after creating it could fail with 404** (directory replica lag), and on E5 left a Conditional Access policy behind. New `Invoke-BtDeleteWithRetry` (8 tries, growing pause) now wraps the revert of created Conditional Access policies, users, groups, directory objects, role assignments and activity-timeout policies. Proven by four consecutive create-and-revert cycles.
- **Known limitation confirmed live:** SPO-01 and SPO-02 cannot restore an unset `DefaultLinkPermission` (reads `None`, cannot be written); the revert sets `View`. Every other value is restored exactly.
- **Found, then fixed in this beta:** `New-BadTenant365Company -AssignLicense` did not recognise the SKU `Microsoft_365_E5_(no_Teams)` and created users unlicensed (fixed, see the first bullet).
- **E5 app:** scoped from Global Administrator to the five documented roles; it stays credentialed (not dormant), like the Business Premium app.

## [0.3.0-beta1] - 2026-12-23

First beta. Business Premium is the validated tier; E5 is partly verified. See `RELEASE-NOTES.md` for the limitations.

### Closing batch (Business Premium)
- **ENT-01 live-effect proof:** with a test Conditional Access policy that blocks legacy authentication in place, ENT-01 disabled it (ledger prior state `enabled`) and revert restored it; the test policy was then deleted by ID.
- **PUR-01 defect fixed, then live-effect proof:** `Get-/Set-AdminAuditLogConfig` exist in both the Exchange and the Compliance session, and an unqualified call used the Compliance copy, which reported the audit log as off when it was on. PUR-01 therefore recorded a wrong prior state and its revert did not restore the log. It now calls the Exchange copy explicitly, as does the `AdminAuditLogConfig` revert handler (new private helper `Get-BtExoModuleName`). Verified live: prior `True`, read `False` after deploy, back to `True` after revert.
- **Least privilege:** the Business Premium app's service principal was scoped down from Global Administrator to the five documented roles. A full `-All -WhatIf` preview was unchanged (71 previews, 5 `NotImplemented`, 0 failed at that time; 70 and 6 since ORG-04 was closed), and EXO-02, MDO-02, TMS-02, SPO-03 and PUR-02 deployed and reverted live under the scoped roles. The app still holds `RoleManagement.ReadWrite.Directory`.
- **Key handling:** the exported `.pfx` was moved out of the project tree; `docs/SETUP.md` now says to keep it outside the module folder.
- Version raised from 0.2.0 to 0.3.0 with prerelease label `beta1`. The ledger now records `0.3.0`.

### E5 tenant validation (2026-12-23)
- Second tenant: Microsoft 365 E5, own app registration and certificate, own `config-e5.json` and output folder. All five surfaces connected app-only.
- **Proven on both tenants:** ENT-25A, ENT-25B, MDO-08 (Safe Documents read back off and restored; the service confirmed the feature is E5-only).
- **Confirmed on both:** ORG-05 (Customer Lockbox already off, so a no-op; the write path was never exercised), PUR-04 (assertion: no enforcing DLP or retention covers Copilot; E5 also has six enforcing retention policies, none for Copilot).
- **ENT-13:** same failure on E5 as on Business Premium (the service accepts the write, then drops the legacy consent policy). It is not specific to Business Premium; the cause is still unknown.
- **MDO-09: partly verified.** The Strict preset is enabled on E5 (reported, not changed). Priority-account tags cannot be read from automation: `Get-UserTag` does not exist, and `Get-User -IsVIP` and a VIP filter are not available in the app-only session. Check them in the Defender portal.
- **Reference scenarios live-verified (2026-12-23, BP):** all five original references (ENT-01, EXO-01, PUR-01, SPO-01, TMS-01) are now deployed, read back and reverted live with a real effect. SPO-01 and TMS-01 matched their prior state exactly; ENT-01 and PUR-01 first ran against a tenant that was already vulnerable and were then re-tested against a secure starting state (see the closing batch above). ENT-04 to ENT-09, ENT-15 and ORG-04 remain preview-only.
- **Changed:** `Remove-BadTenant365Deployment -Latest` now logs the newer runs it passed over (previews, already reverted, or runs that changed nothing), names the run it chose, and asks for confirmation before reverting; `-Force` skips the prompt and `-RunId` chooses explicitly. This closes a footgun where `-Latest` after a no-change deployment silently reverted the company run.
- **Docs:** `docs/SETUP.md` now lists all 16 Graph permissions, removes the stale v0.1.0 "only five scenarios deploy" statements, explains setting up a second tenant, and has a "Known limitations" section (E5 mostly unverified, preset security policies can mask MDO-01 to MDO-07, ENT-13 and MDO-09 limits, scenarios never run live, licence needs). The README notes that this release is a beta and that four of the five reference scenarios were only previewed.
- Catalogue bookkeeping: every scenario's YAML `status` now states what was proven on Business Premium and on E5, and `_implementation/STATUS.md` holds the single authoritative proof table, rebuilt from the run ledgers and logs. It corrects earlier tallies: ENT-04 to ENT-09, ENT-15 and ORG-04 were only previewed with `-WhatIf` on Business Premium (not live no-ops), and the references ENT-01, TMS-01, SPO-01 and PUR-01 were never run live. MDO-09 now reads priority accounts with `Get-User -IsVIP` (also unavailable in the app-only session, so still reported as "could not verify").
- The six "awaiting E5-tenant validation" statuses were updated accordingly. `.gitignore` now also covers `config-*.json`, `BadTenant365-output*/` and `cert-e5/`.

## [0.2.0] - 2026-12-23

### Final state of this round
- Catalogue = 76 scenarios: **69 working** (5 reference + 57 implemented originals + 7 split tickets), 2 no-op parents
  (ENT-10, ENT-25), **5 closed as will-not-implement** (ENT-10C, ENT-26, MDO-11, ORG-01, TMS-05), 0 blocked, 0 backlog. [ORG-04 was closed too on 2026-12-24: now 68 working and 6 will-not-implement.]
- Tested live against a Business Premium CDX tenant (deploy, read back, revert). ENT-13 is a **documented tenant
  limitation**: it works as designed but the service drops the legacy consent policy in that tenant, so it ends Failed there.
- Licensing note: that tenant has Business Premium plus ONE standalone Entra ID P2 licence and no E5. Features that need
  P2-class licences (PIM in ENT-20, entitlement management in ENT-25A/B) were proven there only thanks to that P2 licence.
  Six scenarios were therefore flagged "awaiting E5-tenant validation" at release time (ENT-25A, ENT-25B, MDO-08, MDO-09,
  ORG-05, PUR-04). That validation has since been done in a separate E5 tenant: see "E5 tenant validation" in the
  [Unreleased] section above; the per-scenario results are in `_implementation/STATUS.md` (proof table) and
  `_implementation/03_done/LICENSING-STATUS.md`.
- Offline helper tests extended to the round-2 helpers (New-BtCaPolicy, New-BtEmCatalogWithGroup, the four SharePoint site wrappers).
- Incident: an ad-hoc, chat-supplied purge filter (never part of the code) permanently deleted the stock CDX group
  "X1050 Launch Team" (2026-12-23). The audit log showed it as the only non-tool object removed. The repo's only purge code,
  `Remove-BtDeletedItem`, is ID-scoped to ledger-created objects behind `-PurgeDeleted`; no purge by name pattern exists.
- Module version raised from 0.1.0 to 0.2.0 (64 new scenarios, two new revert types, many live fixes since the scaffold).

### Closed (will not implement)
- ENT-10C (the service refuses any new Conditional Access policy using the retired "Require approved app"
  control, even disabled; live-tested twice), ENT-26 (needs real third-party identity providers), MDO-11 (system alerts cannot be
  disabled programmatically), ORG-01 (no documented write API for the admin-center
  settings), TMS-05 (only cmdlet is documented "do not use outside Teams admin center").
  The stubs stay in `Scenarios/` and report NotImplemented.

### Added (round 2, 2026-12-23)
- ENT-20 (PIM rule weakening), ENT-24 (protected actions, assertion-only), EXO-08 (FullAccess onto a generated
  crown-jewel mailbox), SPO-05 (lab department sites with extra site collection admins).
- ENT-10 split into ENT-10A..E and ENT-25 into ENT-25A..C (single-defect scenarios; the parents are no-ops).
  ENT-10C (retired "approved client app" control) is closed as will-not-implement: the service refuses to create such a policy.
- Revert types MailboxPermission and SPOSite; helpers New-BtCaPolicy, New-BtEmCatalogWithGroup and the site wrappers
  in Private/Invoke-BtSpoTenant.ps1.

### Added
- Lab-tenant safety gate (`Assert-BtLabTenant`) before every deploy, company provisioning
  and revert: config `labTenantIds` allow-list (required), Graph tenant must match,
  tenants with verified custom domains refused unless `allowCustomDomains: true`.
- One-time confirmation before a real deployment (`-Force` skips it).
- Workload aliases (`Exchange`, `SharePoint`, `Defender`/`MDO`, `Entra`, ...); unknown
  workload names now throw instead of silently matching nothing.
- Linux/macOS support: .NET certificate creation and store lookup, `-Certificate` object
  for Exchange/S&C/Teams, PnP.PowerShell for SharePoint (`Get-/Set-BtSpoTenant`), fixed
  connection order to avoid assembly conflicts.
- Company generator adds users to their department groups.
- TMS-01 rewritten: `AllowPublicUsers` (retired by Microsoft 5 May 2025, no longer a
  module parameter) removed - the old code would have failed; now also allows all known
  domains, clears the blocked list, allows inbound consumer and trial tenants, and
  ledgers allowed/blocked lists for an exact revert (`Restore-BtTeamsFederation`).
- Company generator: `usageLocation` on every user, `-AssignLicense` (SKU by config or
  preference list, stops at free units), `-DisableCdxPersonas` (disables, never deletes,
  stock CDX users; revertible), CSPRNG passwords with guaranteed complexity, skips
  existing users, reuses existing groups, detects names held in the recycle bin.
- `Remove-BadTenant365Deployment -PurgeDeleted` permanently purges deleted users/groups/
  apps (confirmed prompt) so the same company can be re-provisioned.
- Windows `sharePointModule: SPO` path now signs in app-only with the certificate object.
- `Initialize-BadTenant365App -CreateAppRegistration` also creates the service principal;
  on Linux/macOS restricts the .NET key store and PFX to mode 700/600.
- `.gitignore` for PFX/keys/config/run output.
- Fallback YAML parser keeps lists and flow lists (matches powershell-yaml on all 68
  files); ledger kept in memory (one write per entry); ledger version read from manifest.
- ENT-01 also turns off Security Defaults (which block legacy auth on their own), ledgered
  with revert. Documents the side effect (Security Defaults MFA removed) and that
  Exchange Online has retired Basic auth service-wide.

### Fixed
- `-WhatIf` deployment crashed on the first skipped scenario (ledger never written).
  Preview runs now write a run folder marked `whatIf` and run each scenario's own
  read-only preview.
- Revert reported success for entries it never undid (TMS-01, EXO-01 remote domain,
  Exchange org config). Revert now returns Reverted / Manual / Failed per entry; added
  handlers for RemoteDomain, HostedOutboundSpamFilterPolicy, CsTenantFederationConfiguration,
  OrganizationConfig, SPOTenantSetting; CA policy restore uses a hashtable body.
- Revert refuses ledgers from another tenant, preview runs and already-reverted runs
  (`-Force` to replay); `-Latest` skips those. Ledgers are stamped when reverted.
- `New-BadTenant365Deployment` with no selection no longer deploys the whole catalogue.
- Company provisioning always gets its own run (never appended to a deployment ledger).
- Explicit `Connect-BadTenant365` parameters now override config `workloads` /
  `sharePointModule`.
- Run IDs include milliseconds (two runs in one second shared a folder).
- `Write-BtLog` positional `Level` parameter.
- Permission checklist: added `Policy.Read.All`, `Organization.Read.All`; clarified that
  one `Exchange.ManageAsApp` covers Exchange and S&C.

## [0.1.0] - 2026-12-22

Initial scaffold.

### Added
- Module skeleton: manifest, loader, public surface
  (`Connect-BadTenant365`, `Initialize-BadTenant365App`, `New-BadTenant365Company`,
  `New-BadTenant365Deployment`, `Remove-BadTenant365Deployment`).
- Engine internals: structured logging, YAML scenario loader (+minimal fallback parser),
  per-run ledger, shared revert map (`RevertMap.psd1`) and revert engine.
- Single-certificate app-only connection across Graph, Exchange Online, Security &
  Compliance, Teams and SharePoint.
- Randomized fictional-company generator with additive, ledgered provisioning.
- 68 scenario definitions (`scenarios-yaml/`, metadata-only v0 schema).
- 68 wired scenario functions: 5 reference implementations (ENT-01, EXO-01, TMS-01,
  SPO-01, PUR-01) and 63 documented stubs.

### Scenario write-path status (from Microsoft Learn research)
- **Confirmed / Ready:** ~58 scenarios have a confirmed Graph resource or cmdlet.
- **Confirmed with caveats:**
  - `ENT-24` deletion safeguards — beta, multi-step (protected actions + CA auth context).
  - `MDO-10` Teams ZAP half likely rides the shared anti-malware/anti-spam ZAP toggles.
  - `TMS-05` `Set-CsTeamsAppPermissionPolicy` works but Microsoft documents it as
    "do not use outside the Teams admin center" — decide before including.
  - `PUR-04` Copilot/AI controls — retention half scriptable
    (`Set-AppRetentionCompliancePolicy -Applications "User:M365Copilot"`); the DLP/label
    half runs through Purview one-click wizards with no documented PS/Graph equivalent
    (scope down to retention-only, or treat as portal-only).
- **Unresearched:** `ENT-26` abandoned external user flows — needs a dedicated lookup
  on `identityProviders` / `authenticationEventsFlow` write support.

### Known limitations
- Nothing executed against a live tenant; first run = validation pass.
- Classic SharePoint module app-only cert support varies by build; set
  `sharePointModule: "PnP"` in config if `Connect-SPOService` cert auth fails.
- CDX dummy-object removal in `New-BadTenant365Company` is a conservative stub pending
  confirmation of the CDX sample-object marker.
