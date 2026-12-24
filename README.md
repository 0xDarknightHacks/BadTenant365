# BadTenant365

A PowerShell tool that deliberately misconfigures a **Microsoft 365 CDX demo tenant** so it can be used as a cyber range — for penetration testing, security auditing, detection engineering and incident-response practice, and for teaching interns on throwaway tenants.

> ⚠️ **For disposable lab / demo (CDX) tenants only. Never run against a production tenant.**
> The tool's purpose is to *create* weaknesses. The operator is expected to be the tenant's Global Administrator and to discard or revert the tenant afterwards.
> Writes are refused unless the tenant ID is in `labTenantIds` and the tenant has no verified custom domain. See [SECURITY.md](SECURITY.md).

**Version 1.0.0** - 76 catalogue entries: 68 working scenarios, 2 no-op parents and 6 closed as will-not-implement. Per-scenario evidence is in `_implementation/STATUS.md`; the accepted limitations are in `RELEASE-NOTES.md`. Licensed under the [MIT License](LICENSE).

---

## What it does

- Replaces the throwaway CDX dummy objects with a **randomly generated fictional company** (users, groups, departments) that acts as realistic attack surface.
- Deploys **deliberately vulnerable configurations** across cloud-only workloads, selected by workload or by individual scenario.
- Records **every change to a per-run ledger** so a deployment can be **reverted** — undoing only what the tool added.

### Scope (cloud-only)

| Workload | Surface used |
|---|---|
| Entra ID (+ M365 org settings) | Microsoft Graph |
| Exchange Online | Exchange Online PowerShell |
| Defender for Office 365 | Exchange Online PowerShell |
| SharePoint / OneDrive | PnP.PowerShell (any OS) or SharePoint Online module (Windows) |
| Teams | Teams PowerShell |
| Purview | Exchange Online / Security & Compliance PowerShell |

Everything is written via **PowerShell paired with Graph APIs/modules**. Scenarios that require an onboarded/enrolled device (Intune endpoint posture, Defender AV on devices, etc.) are **out of scope** by design.

The catalogue currently holds **76 scenarios** (`scenarios-yaml/`): 68 original entries plus 8 single-defect tickets split from ENT-10 and ENT-25.

---

## Design

```
BadTenant365/
├─ BadTenant365.psd1 / .psm1      module manifest + loader
├─ Public/                        Connect / Initialize-App / New-Company / New+Remove-Deployment
├─ Private/                       engine: logging, scenario loader, ledger, revert map + engine,
│                                 lab-tenant safety gate, SharePoint (PnP/SPO) wrappers
├─ Scenarios/                     one Deploy-Bt<ID> function per scenario (76)
├─ scenarios-yaml/                the 76 scenario definitions (YAML, metadata-only v0)
├─ config/                        config example
├─ data/                          company-generator name pools
└─ docs/SETUP.md                  step-by-step setup guide
```

- **Single app + single certificate** authenticates all five workload surfaces. Client secrets are **not** sufficient (Exchange, S&C and SharePoint require certificate-based app-only auth).
- **Revert is centralised**: the run **ledger** records what was touched; the shared **revert map** (`Private/RevertMap.psd1`) says how to undo each object type. Scenarios never undo by guesswork.
- **Resilient orchestration**: one failing/unimplemented scenario is recorded and skipped; the run continues and produces a `summary.json`.

---

## Prerequisites

- A **disposable** Microsoft 365 CDX / demo tenant and an account that can register an Entra app and grant admin consent (Global Administrator).
- **PowerShell 7.2 or later** on Windows, Linux or macOS.
- Modules: Microsoft.Graph (Authentication, Identity.SignIns, Identity.DirectoryManagement, Applications, Identity.Governance, Users, Groups, Users.Actions), ExchangeOnlineManagement, MicrosoftTeams, and PnP.PowerShell (any OS) or Microsoft.Online.SharePoint.PowerShell (Windows). `powershell-yaml` is optional.
- One Entra app with a certificate credential; the exact permissions and roles are in **docs/SETUP.md**.

## Quick start

```powershell
# 0. One-time: create the cert + see the permissions to grant
Import-Module ./BadTenant365/BadTenant365.psd1
Initialize-BadTenant365App -ExportPfx

#    → register the app, upload the .cer, grant + consent the listed permissions
#      and roles, then fill in config/badtenant365.config.json

#    → add the lab tenant's ID to "labTenantIds" in the config: nothing is written to a
#      tenant that isn't listed (safety gate; tenants with custom domains are refused too)

# 1. Connect
Connect-BadTenant365 -ConfigPath ./config/badtenant365.config.json

# 2. (optional) Add a fictional company; disable the stock CDX sample users; license it
New-BadTenant365Company -UserCount 40 -Provision -DisableCdxPersonas -AssignLicense

# 3. Deploy vulnerabilities — preview first (a selection is mandatory)
New-BadTenant365Deployment -Workload Exchange,Teams -WhatIf
New-BadTenant365Deployment -Workload Exchange,Teams

# 4. Later: revert the most recent run (call once per run: deployment, then company).
#    -Latest names the run it picked and asks you to confirm; a run that changed nothing is skipped.
Remove-BadTenant365Deployment -Latest
Remove-BadTenant365Deployment -Latest -PurgeDeleted   # also empties the recycle bin
```

See **docs/SETUP.md** for the full step-by-step guide.

---

## Safety

Every write (deployment, company provisioning, revert) first passes a **lab-tenant
safety gate**: the tenant ID must be in config `labTenantIds`, Graph must be signed in to
that tenant, and tenants with verified custom domains are refused (override:
`allowCustomDomains`). Real deployments ask for one confirmation (`-Force` skips it).
Revert refuses ledgers from another tenant, `-WhatIf` runs and already-reverted runs.

## Scenarios that will not be implemented

These six catalogue entries are closed permanently. Their files in `Scenarios/` remain as stubs and are reported as *NotImplemented* in a run.

| ID | Status | Why |
|---|---|---|
| ENT-10C | Will not implement | The service refuses to create any new Conditional Access policy using the retired "Require approved app" control, in report-only and in disabled state (live-tested twice). |
| ENT-26 | Will not implement | Needs real third-party identity providers to federate against; out of scope for a self-contained tool. |
| MDO-11 | Will not implement | No write path exists: system alert policies cannot be disabled programmatically. |
| ORG-01 | Will not implement | No documented write API for these org-wide admin-center settings. |
| ORG-04 | Will not implement | Microsoft Learn documents third-party storage in Microsoft 365 on the web only as an admin center toggle, with no programmatic path (on by default, so already vulnerable). |
| TMS-05 | Will not implement | The only known cmdlet is documented "do not use outside the Teams admin center". |

## Implementation status (v1.0.0)

This is a **working framework with the catalogue wired in**. The engine (connect, company generator, orchestrator, ledger, revert) is implemented. Scenario *deploy logic* is delivered as:

- **5 reference implementations** — one per surface — fully written against the confirmed cmdlets/APIs: `ENT-01` (CA legacy-auth blocks + Security Defaults), `EXO-01`, `TMS-01` (all domains, consumer, trial; no retired `AllowPublicUsers`), `SPO-01` (PnP or SPO), `PUR-01`. All five have automated revert. Validation status (Business Premium): all five were deployed, read back and reverted live with a real effect (ENT-01 against a test legacy-auth-blocking Conditional Access policy, PUR-01 turning a running audit log off and back on).
- **63 further implemented scenarios** (56 of the original tickets plus 7 single-defect tickets split from ENT-10 and ENT-25), giving **68 working scenarios** in total. Two parents (ENT-10, ENT-25) are no-ops that point to their splits.
- **6 closed as will-not-implement** (ENT-10C, ENT-26, MDO-11, ORG-01, ORG-04, TMS-05; see above): their stubs remain, throw `NotImplementedException`, and the orchestrator records them as *NotImplemented* and continues.

The scenarios have been **tested live against a Business Premium CDX tenant** (deploy, read back, revert). Some of them found the tenant already vulnerable and changed nothing, some are read-only assertions, and **ENT-13 is a documented tenant limitation** (it works as designed but fails in that tenant). The six E5-flagged scenarios were then checked in a separate Microsoft 365 E5 tenant: ENT-25A, ENT-25B and MDO-08 are proven there too, ORG-05 (already off) and PUR-04 (assertion) are confirmed, MDO-09 is only partly verified (priority-account tags cannot be read from automation), and ENT-13 fails the same way on both tenants (see `_implementation/STATUS.md` and `_implementation/03_done/LICENSING-STATUS.md`). Per-scenario evidence is in the proof table in `_implementation/STATUS.md`: of the 68 working scenarios, 55 were live-deployed and reverted on Business Premium (54 fully, MDO-10 partly), 5 were live no-ops (the tenant was already vulnerable), 1 (ENT-13) is a documented limitation, and 7 (all assertion-only) were never written live there. On the E5 tenant a full baseline-verified pass (baseline, deploy, independent read, revert, baseline) came out clean for 56 of 59 testable scenarios, and the other three (EXO-04, SPO-04, TMS-04) were then proven by forcing the secure state first. Treat the first run against any new tenant as a **validation pass**: preview with `-WhatIf` first, and read `CHANGELOG.md` for the known caveats.

**Known limitations** (full list in `docs/SETUP.md`): validated on a Business Premium tenant and then an E5 tenant with a full baseline-verified pass: 56 of 59 testable scenarios clean (EXO-04, SPO-04 and TMS-04 were already vulnerable there, so nothing was written in the pass; each was then proven by forcing the secure state first). ORG-05's write path has never run live (the setting was already off on both tenants). ENT-12, ENT-17, ENT-20 and MDO-10 are partial. If a Standard or Strict preset security policy is enabled, MDO-01 to MDO-07 may succeed and revert cleanly yet be overridden for the recipients it covers. ENT-13 fails by design on both tested tenants, and MDO-09 cannot read priority-account tags.

To implement a stub: open its file in `Scenarios/`, perform the documented write, record changes with `Add-BtLedgerEntry` using an `ObjectType` present in `RevertMap.psd1`, honour `$Context.WhatIf`, and delete the `throw`.

## License

[MIT](LICENSE). The licence grants broad reuse and disclaims all warranty and liability; it does not authorise use against tenants you do not own or administer. See [SECURITY.md](SECURITY.md).
