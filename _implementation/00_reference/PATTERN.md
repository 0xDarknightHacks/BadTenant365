# PATTERN - how a BadTenant365 scenario is implemented

Verified against the real files (an earlier draft described helpers that did not exist; corrected by
reading the code): Scenarios ENT-01, EXO-01 (verified live), PUR-01, TMS-01, SPO-01; Private/New-BtRunContext.ps1
(Add-BtLedgerEntry), Private/Invoke-BtRevertEntry.ps1, Private/RevertMap.psd1,
Public/New-BadTenant365Deployment.ps1. Every ticket points here instead of re-deriving it. Read this fully before
touching a stub.

## 1. File and function contract
- One file per scenario: `Scenarios/<ID>-<slug>.ps1` (already exists as a stub - edit it,
  keep the file name). It dot-sources into the module scope; nothing is exported.
- Exactly one entry point: `function Deploy-Bt<IDWITHOUTDASH> { [CmdletBinding()] param([Parameter(Mandatory)] $Context) ... }`
  e.g. `ENT-02` -> `Deploy-BtENT02`. The orchestrator resolves it by that name.
- Extra helper functions in the same file are allowed (see TMS-01) but must be prefixed `Bt`
  and be unique module-wide. Shared helpers belong in `Private/` (see section 6).
- Replace the stub header's "STATUS: STUB..." block with: what the scenario changes, the
  exact vulnerable state produced, side effects, licence/permission needs, known limits.
- Delete the `throw [System.NotImplementedException]`. A scenario that cannot be done with
  confidence is NOT half-implemented: it stays a stub and its ticket goes to `02_blocked/`.

## 2. `$Context`
`Config`, `Connections` (hashtable of connected surfaces), `Scenario` (YAML object),
`RunContext`, and **`WhatIf`** (bool). The orchestrator already checked that the surfaces named
in `write_path` are connected, that the tenant passed the lab-tenant safety gate, and (for a
real run) that the operator confirmed. Scenarios do not re-check these.

## 3. Execution shape (the order matters)
1. **Read** current state with the read cmdlet (Get-*). Reads always run, even under WhatIf.
2. **Decide** whether a change is needed. If the tenant is already in the vulnerable state,
   log INFO and return without writing or ledgering (idempotent).
3. **WhatIf branch**: if `$Context.WhatIf`, log one INFO line saying exactly what would change
   (current -> intended), then `return`. No write, no ledger entry.
4. **Capture prior state** into a hashtable BEFORE writing. Only capture what the revert needs,
   use plain types (string/bool/int/array of string) so it survives the JSON round-trip.
5. **Write** with `-ErrorAction Stop`.
6. **Ledger** immediately after each successful write:
   `Add-BtLedgerEntry -ScenarioId '<ID>' -Action Modified|Created -ObjectType <T> -ObjectId <id> -PriorState <hashtable> -Detail <text>`
   One ledger entry per object touched. Never ledger something you did not change.
7. Log OK. For multi-object scenarios, catch per object, keep going, and `throw` a summary at
   the end if anything failed (so the run records `Failed`, but successes stay ledgered).

Never: write without first capturing prior state; ledger before the write succeeds; leave
credentials or secrets in ledger/detail text; use `-Force`/`-Confirm:$false` to bypass a
service-side safeguard; touch objects the run did not create/identify (tenant-specific user
data, the admin running the tool, the app's own service principal).

## 4. Action and ObjectType conventions
- `Created`: object did not exist; revert deletes it. ObjectId = the id revert needs.
- `Modified`: object existed (singletons like org config are always Modified); PriorState required.
- ObjectType must be a key in `Private/RevertMap.psd1`. If none fits, ADD one there
  (Surface / CreatedUndo / ModifiedUndo text) AND add a handler to `$handlers` in
  `Private/Invoke-BtRevertEntry.ps1`, keyed `"<ObjectType>:<Created|Modified>"`. A type with a
  RevertMap entry but no handler reverts as **Manual** - acceptable only if the undo genuinely
  cannot be automated (say so in the ticket).
- **`GraphResource`** (added in this workspace; RevertMap + handlers `GraphResource:Modified` = PATCH prior to ObjectId path,
  `GraphResource:Created` = DELETE ObjectId path). Preferred for any Graph singleton/object; no further handler needed.
- Handlers that exist now (44 keys in `$handlers`, Private/Invoke-BtRevertEntry.ps1):
  - Graph: GraphResource:Created/Modified, AuthenticationMethodsPolicy:Modified, DeviceRegistrationPolicy:Modified,
    ConditionalAccessPolicy:Created/Modified, SecurityDefaultsPolicy:Modified, EntraUser:Created/Modified,
    EntraGroup:Created, AppRegistration:Created, DirectoryObject:Created, RoleAssignment:Created,
    ActivityBasedTimeoutPolicy:Created.
  - Exchange / Defender: ExternalInOutlook:Modified, TransportConfig:Modified, SharingPolicy:Modified,
    OwaMailboxPolicy:Modified, HostedContentFilterPolicy:Modified, HostedConnectionFilterPolicy:Modified,
    MalwareFilterPolicy:Modified, AntiPhishPolicy:Modified, SafeLinksPolicy:Created, SafeAttachmentPolicy:Created,
    AtpPolicyForO365:Modified, TeamsProtectionPolicy:Modified, ReportSubmissionPolicy:Modified,
    DkimSigningConfig:Modified, RemoteDomain:Created/Modified, HostedOutboundSpamFilterPolicy:Modified,
    TransportRule:Created, OrganizationConfig:Modified, AdminAuditLogConfig:Modified, MailboxPermission:Created.
  - Compliance: ProtectionAlert:Modified, DlpCompliancePolicy:Created, Label:Created.
  - Teams: CsTeamsMessagingPolicy:Modified, CsTeamsMeetingPolicy:Modified, CsTeamsClientConfiguration:Modified,
    CsTenantFederationConfiguration:Modified.
  - SharePoint: SPOTenantSetting:Modified, SPOSite:Created.
  RevertMap types with NO handler (revert reports Manual): AuthorizationPolicy, MailboxAuditConfig,
  EmailTenantSettings, RetentionCompliancePolicy, LabelPolicy, CsExternalAccessPolicy, CsTeamsAppPermissionPolicy
  (no scenario uses them; use GraphResource for Graph singletons).
  (Update this list in the ticket Outcome whenever a handler is added.)
- Handlers receive `$id` (ObjectId) and `$prior` (priorState as a hashtable) in scope.

## 5. Surface notes
| write_path | Connect surface | Notes |
|---|---|---|
| Graph / Graph beta | Graph | Import the needed `Microsoft.Graph.*` submodule inside the function. Beta cmdlets live in `Microsoft.Graph.Beta.*`; prefer v1.0, use beta only when the ticket says so. Use `Invoke-MgGraphRequest` for endpoints with no cmdlet. |
| Exchange Online PowerShell | Exchange | EXO cmdlets (also used for PUR-01-style Set-AdminAuditLogConfig). |
| Security & Compliance PowerShell | Compliance | Purview/Defender policy cmdlets. |
| Teams PowerShell | Teams | `Set-Cs*`. Prior values must include list-type settings (see TMS-01 `Restore-BtTeamsFederation`). |
| SharePoint module | SharePoint | Use `Get-/Set-BtSpoTenant` (PnP on Linux/macOS, SPO on Windows). Site-level cmdlets differ by flavour: write a small wrapper in `Private/Invoke-BtSpoTenant.ps1` rather than calling SPO-only cmdlets directly. |

## 6. Shared helpers (Private/)
`Private/Invoke-BtScenarioHelpers.ps1` (written in this workspace; ENT-01/EXO-01/etc. do NOT use it, they are inline):
- `Invoke-BtSettingChange -Context -ScenarioId -ObjectType -ObjectId -Current -Desired -Write [-Label]`: compare ->
  skip if already vulnerable -> WhatIf log -> capture prior of changed keys -> `& $Write $changes` -> ledger Modified.
  `-Write` = `{ param($c) Set-Thing -Identity X @c -ErrorAction Stop }` so Desired keys must be real parameter names
  for Exchange/Teams. Nested hashtable Desired = subset compare. Returns nothing.
- `Invoke-BtGraphJson -Method -Uri [-Body]` (Invoke-MgGraphRequest wrapper; paths like `/v1.0/...`).
- `Set-BtGraphSetting -Context -ScenarioId -Uri -Desired [-Label]`: GET singleton, PATCH differing props, ledger
  `GraphResource`/Modified (ObjectId = Uri, PriorState = old values, nested shape preserved).
- `Disable-BtCaPolicies -Context -ScenarioId -Match <scriptblock, $_ = SDK policy> -Reason`: disable ENABLED CA
  policies that match; ledger each as ConditionalAccessPolicy/Modified @{state}.
- `Disable-BtSecurityDefaults -Context -ScenarioId -Reason`. Limitation: re-enabling fails while any CA policy is
  enabled, so across scenarios revert order can leave that entry `Failed` (re-enable by hand after CA is off).
- Value plumbing: `ConvertTo-BtPlainValue`, `Get-BtMember`, `Test-BtSameValue`, `Get-BtPriorSubset`, `Get-BtPresentProps`, `Get-BtAcceptedDomainNames`.
- Further helpers in the same file (added during implementation and live fixes): `Invoke-BtGraphRetry` (retries Graph calls that fail right after an object is created: 404,
  `NoBackingApplicationObject`, `PrincipalNotFound`; used by ENT-22, ENT-23, ENT-28 and the `AppRegistration:Created` revert), `New-BtLabApp` (creates a `BT365-` lab app registration),
  `New-BtRandomPassword`, `Set-BtDirectorySetting` (groupSettings, ENT-18), `Get-BtAuthMethodODataType` (authentication-methods `@odata.type` mapping),
  `New-BtCaPolicy` (ENT-10A, 10B, 10D, 10E), `New-BtEmCatalogWithGroup` (ENT-25A/B).
- `Invoke-BtSpoTenant.ps1`: `Get-BtSpoTenant`, `Set-BtSpoTenant` (5-minute read cache, cleared by Set), and the site wrappers `Get-BtSpoSite`, `New-BtSpoSite`, `Add-BtSpoSiteAdmin`,
  `Remove-BtSpoSite` (PnP and SPO flavours; the SPO flavour has only been mock-tested).
- Scenario-local helpers (inside one scenario file, allowed by section 1): `Get-BtTeamsDomainNames`, `Get-BtTeamsFederationState`, `Restore-BtTeamsFederation` in TMS-01.
- Engine files in `Private/` (not scenario helpers): `Assert-BtLabTenant`; `Get-BtScenario.ps1` (`Get-BtScenarioRoot`, `ConvertFrom-BtYaml`, `ConvertFrom-BtYamlScalar`, `ConvertTo-BtObject`,
  `Get-BtScenario`, `Resolve-BtWorkloadName`, `Get-BtScenarioCatalog`); `Invoke-BtRevertEntry.ps1` (`ConvertTo-BtHashtable`, `Remove-BtDeletedItem`, `Invoke-BtRevertEntry`, `Out-Result`);
  `New-BtRunContext.ps1` (`New-BtRunContext`, `Add-BtLedgerEntry`, `Get-BtLedger`, `Set-BtLedgerReverted`); `Resolve-BtScenarioFunction.ps1` (`Resolve-BtScenarioFunction`, `Get-BtRevertMap`); `Write-BtLog`.
  (Function inventory taken from a code scan on 2026-12-23. The purpose text above is from the tickets and the live fixes; the two functions `Get-BtPresentProps` and `Get-BtAcceptedDomainNames` are listed by name only.)
Add new shared helpers to this file (or a new Private/Invoke-Bt<Area>Helpers.ps1) and list them here.

## 7. Weakness-by-removal vs weakness-by-creation
The environment is a CDX tenant, which may contain few or no protective policies already.
- If the protective control exists -> weaken/disable it (ledger prior state).
- If the tenant is already weak (control absent) -> log INFO, no-op (idempotent).
- Only CREATE new objects when the vulnerable state itself requires an object (e.g. an app
  with a wildcard redirect URI, a transport rule that bypasses filtering). Name every created
  object with the prefix `BT365-` so it is identifiable, ledger it as Created, and make it
  harmless outside the lab (no real credentials, example.* domains where a domain is needed).

## 8. Validation (no shell in the authoring session)
The authoring agent cannot run anything. Validation is by the operator at checkpoints:
1. Parse + import: `Import-Module ./BadTenant365.psd1 -Force`
2. Per-scenario preview: `New-BadTenant365Deployment -ScenarioId <ID> -WhatIf`
3. Live: deploy, verify with the read cmdlet, `Remove-BadTenant365Deployment -Latest`, verify restored.
A ticket is "done" when implemented with documented doubts; it is only "verified" after step 3.
Mark unverified assumptions explicitly in the ticket Outcome under "Assumptions to verify live".

## 9. Ticket moves without a shell
The authoring agent cannot delete or rename files. To "move" a ticket it writes the full ticket
(with Outcome) to the destination shelf and overwrites the backlog copy with a one-line
tombstone beginning `MOVED ->`. `STATUS.md` is authoritative. Tombstones are cleaned up by the
operator with the command printed at each checkpoint.
