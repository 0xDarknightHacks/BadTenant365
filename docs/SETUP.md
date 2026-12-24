# BadTenant365 — Step-by-Step Setup Guide

This guide takes you from a freshly provisioned CDX demo tenant to a deployed, revertible
set of deliberate misconfigurations.

> ⚠️ **Disposable lab/demo (CDX) tenants only.** You must be the tenant's Global
> Administrator. Do not run this against production.

---

## 0. Prerequisites

Install these before you start.

- **PowerShell 7.2+** (`$PSVersionTable.PSVersion`). Required for reliable
  certificate-based app-only auth across modules.
- **PowerShell modules:**
  ```powershell
  Install-Module Microsoft.Graph               -Scope CurrentUser
  Install-Module ExchangeOnlineManagement      -Scope CurrentUser   # Exchange + Security & Compliance
  Install-Module MicrosoftTeams                -Scope CurrentUser
  Install-Module PnP.PowerShell                -Scope CurrentUser   # SharePoint (required on Linux/macOS)
  # Windows only, optional alternative to PnP (set sharePointModule = "SPO"):
  Install-Module Microsoft.Online.SharePoint.PowerShell -Scope CurrentUser
  # Optional (a built-in fallback parser covers the catalogue):
  Install-Module powershell-yaml               -Scope CurrentUser
  ```
- A **CDX demo tenant** already provisioned (Business Premium or E5) with its licences
  assigned. Several scenarios depend on the licence being present (Entra ID P2, MDO P2, …).
- **Global Administrator** sign-in for the tenant.
- Outbound HTTPS to `graph.microsoft.com`, `outlook.office365.com`, the Teams/SharePoint
  admin endpoints and `login.microsoftonline.com`.

---

## 1. Create the certificate

From the module folder:

```powershell
Import-Module ./BadTenant365.psd1
Initialize-BadTenant365App -ExportPfx
```

This creates a self-signed certificate (`CN=BadTenant365`, non-CNG) in your
`CurrentUser\My` store, exports the public key to `BadTenant365.cer`, and prints:
- the **certificate thumbprint** (you'll put this in config), and
- the **permission + role checklist** for the app.

On Linux/macOS the certificate is created with .NET and added to the .NET
`CurrentUser\My` store (the `Cert:` drive does not exist there). Keep `BadTenant365.pfx`
out of source control; the store copy is what the tool uses.

**Setting up a second tenant** (for example an E5 tenant next to a Business Premium one): use a separate
certificate, a separate export folder and a separate config file, for example
`Initialize-BadTenant365App -CertSubject 'CN=BadTenant365-E5' -ExportPath ./cert-e5`. A default run exports to
`BadTenant365.cer` in the module folder and would overwrite the first tenant's public key file. Each tenant needs its
own app registration, consent, role and `labTenantIds` entry, and a different `outputRoot` keeps the run ledgers apart.
`-CreateAppRegistration` always generates a new certificate. Run each tenant in its own `pwsh -NoProfile` session.

---

## 2. Register the app and grant permissions

In **Entra admin center → App registrations → New registration**:

1. Name it `BadTenant365`, single-tenant, no redirect URI. Record the
   **Application (client) ID** and **Directory (tenant) ID**.
2. **Certificates & secrets → Certificates → Upload certificate** → upload
   `BadTenant365.cer`. (No client secret — it won't work for Exchange/S&C/SharePoint.)
3. **API permissions →** add these **Application** permissions:
   - **Microsoft Graph:** `Policy.Read.All`, `Policy.ReadWrite.ConditionalAccess`,
     `Policy.ReadWrite.AuthenticationMethod`, `Policy.ReadWrite.Authorization`,
     `Policy.ReadWrite.ConsentRequest`, `Policy.ReadWrite.DeviceConfiguration`,
     `Policy.ReadWrite.CrossTenantAccess`,
     `Organization.Read.All`, `Application.ReadWrite.All`, `Group.ReadWrite.All`,
     `User.ReadWrite.All`, `RoleManagement.ReadWrite.Directory`,
     `AppRoleAssignment.ReadWrite.All`, `AccessReview.Read.All`,
     `EntitlementManagement.ReadWrite.All`, `Directory.ReadWrite.All`
     (`Policy.Read.All` is required alongside `Policy.ReadWrite.ConditionalAccess`;
     `Organization.Read.All` is required by Teams app-only auth and the safety gate.
     That is 16 Graph permissions in total, the same list `Initialize-BadTenant365App` prints. The extra ones are
     needed by specific scenarios: `ConsentRequest` (ENT-13), `DeviceConfiguration` (ENT-15), `CrossTenantAccess`
     (ENT-27), `AppRoleAssignment.ReadWrite.All` (ENT-23), `AccessReview.Read.All` (ENT-21). Without them those
     scenarios fail.)
   - **Office 365 Exchange Online:** `Exchange.ManageAsApp` (covers both Exchange Online
     and Security & Compliance PowerShell)
   - **SharePoint (Office 365 SharePoint Online):** `Sites.FullControl.All`
4. Click **Grant admin consent** and confirm every permission shows *Granted*.

> You can also let the tool register the app:
> `Initialize-BadTenant365App -CreateAppRegistration` **after** an interactive
> `Connect-MgGraph` as Global Administrator. You still grant consent + roles in the portal.

---

## 3. Assign directory roles to the app

Several surfaces need the **app's service principal** to hold a directory role (a Graph
permission alone is not enough). In **Entra admin center → Roles and administrators**,
assign to the `BadTenant365` service principal either:

- **Global Administrator** — simplest for a disposable lab tenant, **or**
- least-privilege: **Exchange Administrator**, **Compliance Administrator**,
  **Teams Administrator**, **SharePoint Administrator**,
  **Authentication Policy Administrator**.

The Business Premium validation tenant ran with exactly the five least-privilege roles (Global Administrator removed).
After the change, a full `-All -WhatIf` preview gave the same result as before (71 previews, 5 `NotImplemented`, 0 failed; now 70 and 6 since ORG-04 was closed as will-not-implement), and
EXO-02, MDO-02, TMS-02, SPO-03 and PUR-02 were deployed and reverted live without a missing-permission error. The other scenarios
were previewed but not re-run live under the scoped roles, and a preview only reads, so if a write fails with an authorisation error
after a role change, check the role first. Note that the app also holds the Graph permission `RoleManagement.ReadWrite.Directory`,
which would let it grant itself a role again, so scoping the roles lowers standing privilege but is not a hard boundary.

**Keep the exported `.pfx` outside the module folder.** If you use `-ExportPfx`, move `BadTenant365.pfx` out of the project tree
straight away (for example to a mode-700 folder in your home directory). The tool uses the copy in the certificate store, not the file.

---

## 4. Fill in the config

```powershell
Copy-Item ./config/badtenant365.config.example.json ./config/badtenant365.config.json
```

Edit `badtenant365.config.json`:

| Field | Value |
|---|---|
| `tenantId` | Directory (tenant) ID from step 2 |
| `clientId` | Application (client) ID from step 2 |
| `certificateThumbprint` | thumbprint from step 1 |
| `organization` | e.g. `contoso.onmicrosoft.com` |
| `sharePointAdminUrl` | e.g. `https://contoso-admin.sharepoint.com` |
| `labTenantIds` | **Required.** Array of tenant IDs you confirm are disposable lab/CDX tenants. Nothing is written to a tenant that isn't listed. |
| `allowCustomDomains` | `false` (default). The safety gate refuses tenants with verified custom domains unless `true`. |
| `sharePointModule` | `PnP` (required on Linux/macOS; auto-selected there) or `SPO` (Windows only) |
| `licensePlan` | `BusinessPremium` or `E5` |
| `workloads` | subset of `Graph, Exchange, Compliance, Teams, SharePoint` |
| `outputRoot` | where run folders/ledgers are written |

> Keep `badtenant365.config.json` out of source control.

---

## 5. Connect

```powershell
Connect-BadTenant365 -ConfigPath ./config/badtenant365.config.json
```

You should see each surface report **connected (app-only)**. If SharePoint fails with a
certificate error, set `sharePointModule` to `PnP` in config and reconnect. If a workload
fails, re-check its permission **and** the matching directory role (step 3).

---

## 6. (Optional) Generate the fictional company

Preview locally first (no writes):

```powershell
$profile = New-BadTenant365Company -UserCount 40 -Seed 1234
$profile.users | Format-Table DisplayName, UserPrincipalName, Department, IsCrownJewel
```

Provision it (additive, ledgered):

```powershell
New-BadTenant365Company -UserCount 40 -Seed 1234 -Provision
```

Options:
- `-DisableCdxPersonas` — disables sign-in (never deletes) for the stock CDX sample users
  (Adele Vance, Megan Bowen, …; list in `data/CompanyProfile.json` → `cdxPersonas`).
  Revert re-enables them.
- `-AssignLicense [-LicenseSkuPartNumber SPE_E5]` — licenses the new users so they get
  mailboxes/Teams/OneDrive; stops when the SKU has no free units. Users always get
  `usageLocation` (config, default `US`), which licensing requires.

Initial passwords come from a cryptographic RNG (upper/lower/digit/symbol), require a
change at next sign-in, and are written to `<outputRoot>/runs/<run-id>/credentials.csv`
(mode 600 on Linux/macOS) — never to the console. Created users/groups are ledgered and
removed on revert. Re-runs skip users that already exist and reuse groups with the same
name (neither is ledgered, so revert won't touch them). Company provisioning is always its
own run, separate from deployments.

Re-provisioning the same seed after a revert: deleted users stay in the Entra recycle bin
for 30 days and keep their names reserved. Revert with `-PurgeDeleted` (irreversible) or
use another `-Seed`.

---

## 7. Deploy the vulnerabilities

Always preview with `-WhatIf` first.

```powershell
# By workload (catalogue names or aliases: Entra, Exchange, Defender/MDO,
# SharePoint, Teams, Purview)
New-BadTenant365Deployment -Workload 'Exchange Online','Teams' -WhatIf
New-BadTenant365Deployment -Workload Exchange,Teams

# By scenario ID
New-BadTenant365Deployment -ScenarioId ENT-01, EXO-01, SPO-01, PUR-01

# Everything
New-BadTenant365Deployment -All
```

A selection (`-Workload`, `-ScenarioId` or `-All`) is mandatory. Every real deployment,
company provisioning and revert first passes the **lab-tenant safety gate** (tenant in
`labTenantIds`, Graph signed in to that tenant, no verified custom domains) and then asks
for one confirmation (skip it with `-Force`). Under `-WhatIf` each scenario reads current
state and logs what it would change; the run folder is still written and marked as a
preview, and revert ignores it.

Each run creates `<outputRoot>/runs/<run-id>/` with `ledger.json`, `run.log` and
`summary.json`. The summary reports per-scenario status:
`Deployed` / `Skipped` / `NotImplemented` / `Failed` / `WhatIf`.

> As of v1.0.0, 68 of the 76 catalogue entries deploy real changes or report the tenant's state; ENT-10 and
> ENT-25 are no-op parents, and 6 scenarios are closed as will-not-implement and always report
> `NotImplemented` (see README "Implementation status" and "Known limitations" below).

---

## 8. Validate

Confirm the intended weaknesses exist (and that your detections/audit see them). For the
reference scenarios, for example:

```powershell
Get-HostedOutboundSpamFilterPolicy -Identity Default | Select AutoForwardingMode  # EXO-01
Get-AdminAuditLogConfig | Select UnifiedAuditLogIngestionEnabled                   # PUR-01
Get-PnPTenant | Select SharingCapability, DefaultSharingLinkType                   # SPO-01
```

Treat the first full run against a fresh tenant as a **validation pass** — some write
paths were confirmed from documentation only.

---

## 9. Revert

Undo only what a run added, using its ledger:

```powershell
Remove-BadTenant365Deployment -Latest -WhatIf
Remove-BadTenant365Deployment -Latest

# or a specific run
Remove-BadTenant365Deployment -RunId run-20261222-150900
```

`Modified` entries restore the recorded prior state; `Created` entries (e.g. generated
users/groups) are deleted. Each entry is reported as `Reverted`, `Manual` (no automated
handler: the documented undo is shown) or `Failed`; only `Reverted` means it was undone.
`-Latest` picks the newest run with real changes that hasn't been reverted; company and
deployment runs are separate, so call it once per run. A deployment that changed nothing (every scenario was
already vulnerable, or only assertions ran) leaves no ledger entries, so `-Latest` skips it and would pick the
previous run, often the company run. It therefore lists the runs it skipped, names the run it chose and asks
for confirmation (`-Force` skips the prompt; `-RunId <id>` chooses explicitly). A reverted ledger is stamped and
won't replay without `-Force`. Revert refuses a ledger from a different tenant. When in doubt on a truly
disposable tenant, simply discard and reprovision from CDX.

---

## Known limitations (read before a validation run)

The per-scenario evidence (what was deployed and reverted live, on which tenant) is the proof table in
`_implementation/STATUS.md`. In short, as of v1.0.0:

- **Tested on two tenants.** On Business Premium 55 of the 68 working scenarios were deployed and reverted live, and 5 more ran live
  against a tenant that was already vulnerable. On an **E5 tenant** 56 of 59 testable scenarios were deployed, confirmed by an independent
  read, reverted and confirmed back at baseline; EXO-04, SPO-04 and TMS-04 were already vulnerable there (nothing written); EXO-04, SPO-04 and TMS-04 were then each proven by forcing the secure state first, which covers all 59. ORG-05's write path has never run live on either tenant. See
  STATUS.md. Partial on E5: ENT-12 (security-group half), ENT-17 (Authenticator context only), ENT-20 (4 of 10 rules), MDO-10 (no Teams ZAP).
- **Not run live at all:** ORG-04 is closed as will-not-implement (Microsoft Learn documents only an admin center toggle for third-party storage in Microsoft 365 on the web). All five reference
  scenarios were deployed and reverted live with a real effect. 7 scenarios are assertion-only by design (ENT-21, ENT-24,
  MDO-09, MDO-12, ORG-03, PUR-04, PUR-05): they report the tenant's state and change nothing.
- **Many scenarios are no-ops on a tenant that is already vulnerable** (nothing is written and nothing is ledgered).
- **Cmdlets that exist in both the Exchange and the Compliance session** (for example `Get-/Set-AdminAuditLogConfig`) resolve to the
  Compliance copy when called by name, and on the validation tenant that copy misreported the audit log as off. PUR-01 now calls the
  Exchange copy explicitly. An audit of every scenario and helper against the live sessions found no other collision. Reads of that setting lag writes by a few minutes,
  and the service says a change can take up to 60 minutes to take effect.
- **Licences:** MDO-08 (Safe Documents) and ORG-05 (Customer Lockbox) need E5-class licensing to have any effect; ENT-25A/B need
  entitlement management (Entra ID P2); ENT-07, ENT-20 and ENT-21 need at least one Entra ID P2 user.
- **Preset security policies can mask MDO-01 to MDO-07.** If the Standard or Strict preset security policy is enabled for a
  recipient, it takes precedence over custom and default threat policies. The writes still succeed and revert cleanly, but the
  weakness is not in effect for those recipients. An E5 test tenant had the Strict preset enabled; check
  `https://security.microsoft.com/presetSecurityPolicies` first.
- **Some scenarios deliberately do not remove existing protections:** PUR-03 (published label policies), PUR-05 (enabled retention
  policies) and MDO-09 (Strict preset) log a warning and leave them, so they cannot create their weakness in a tenant that already
  has them.
- **ENT-13 (open user consent) fails by design** on the two tenants tested: the service accepts the change and then drops the
  `microsoft-user-default-legacy` policy. It ends `Failed` with an exact revert.
- **MDO-09** cannot read priority-account tags from an app-only session (no `Get-UserTag`, no `Get-User -IsVIP`), so it reports
  "could not verify". **MDO-10** cannot change the Teams ZAP setting; its other two steps work.
- **EXO-08 and SPO-05 need a provisioned, licensed fictional company** (`New-BadTenant365Company -Provision -AssignLicense`).
  New mailboxes can take up to about 40 minutes; until then they report "needs a company" and change nothing.
- **SharePoint default link permission:** an unset tenant *reads* `None` but `None` cannot be written back. SPO-02's revert
  restores `View` in that case, so the value is not restored exactly (an accepted drift). Other SharePoint tenant values that read
  back as `-1` or `None` cannot be written back either.
- **Reads lag writes by minutes** for Conditional Access policies, `authorizationPolicy` and Entra groups. Wait before judging
  a read-back.
- **Six scenarios will not be implemented:** ENT-10C, ENT-26, MDO-11, ORG-01, ORG-04, TMS-05 (reasons in the README).

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `Connect-MgGraph` cert error | Cert not in `CurrentUser\My`, or thumbprint mismatch. Re-check step 1/4. |
| Exchange/S&C connect fails | Missing `Exchange.ManageAsApp` **or** the app lacks the Exchange/Compliance **role** (step 3). |
| SharePoint connect fails | Install `PnP.PowerShell` (auto-used on Linux/macOS). On Windows with `SPO`, update `Microsoft.Online.SharePoint.PowerShell` to a build with app-only certificate sign-in. |
| `Could not load file or assembly … conflicts` | Start a fresh `pwsh -NoProfile` and connect once; modules can't unload assemblies. |
| `Safety gate: …` | Add the tenant ID to `labTenantIds`; grant `Organization.Read.All`; custom-domain tenants are refused by design. |
| Company user skipped "in the Entra recycle bin" | Revert that company run with `-PurgeDeleted`, or use another `-Seed`. |
| Scenario shows `Skipped - surface not connected` | Connect that workload (step 5) / add it to `workloads`. |
| Scenario shows `NotImplemented` | Expected for the 6 scenarios closed as will-not-implement (ENT-10C, ENT-26, MDO-11, ORG-01, ORG-04, TMS-05). |
| YAML parsing odd | Install `powershell-yaml` for full-fidelity parsing. |
