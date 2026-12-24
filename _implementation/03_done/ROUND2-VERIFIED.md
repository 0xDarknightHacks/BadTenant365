# Round 2 (2026-12-23) - implemented and live-confirmed
Moved here from the shelf formerly named 05_awaiting_validation. Everything listed is confirmed by a pasted live run.
The parents ENT-10 and ENT-25 are no-ops superseded by their split tickets. The old ticket files for ENT-10, ENT-24,
ENT-25, EXO-08 and SPO-05 in 02_blocked/ are history only.

| ID | File | What it does | Revert | Live result |
|---|---|---|---|---|
| ENT-10A | Scenarios/ENT-10A-*.ps1 | Report-only all-users MFA policy, no exclusions (no break-glass) | ConditionalAccessPolicy:Created | run-20261223-154219-334, reverted |
| ENT-10B | Scenarios/ENT-10B-*.ps1 | DISABLED policy with includeUsers=None | same | same run, reverted |
| ENT-10D | Scenarios/ENT-10D-*.ps1 | Report-only legacy-auth BLOCK policy (looks protective, enforces nothing) | same | same run, reverted |
| ENT-10E | Scenarios/ENT-10E-*.ps1 | Plain security group excluded from a report-only MFA policy | policy, then EntraGroup:Created | same run, reverted |
| ENT-10 | parent | no-op, points to 10A, 10B, 10D, 10E | - | - |
| ENT-25A | Scenarios/ENT-25A-*.ps1 | Catalog + group resource with no access package | GraphResource:Created (catalog), EntraGroup:Created | same run, reverted |
| ENT-25B | Scenarios/ENT-25B-*.ps1 | As 25A plus a user added directly to the governed group | + EntraUser:Created | same run, reverted |
| ENT-25C | Scenarios/ENT-25C-*.ps1 | Dynamic group, rule (user.accountEnabled -eq true) | EntraGroup:Created | same run, reverted |
| ENT-25 | parent | no-op, points to 25A-C | - | - |
| ENT-24 | Scenarios/ENT-24-*.ps1 | ASSERTION-ONLY: reads protected-action config (CA delete / auth-methods update / authorization update) | none (no write) | tenant already vulnerable; no action settable for authorization policy, none found for auth methods |
| EXO-08 | Scenarios/EXO-08-*.ps1 | FullAccess from the first generated non-crown-jewel mailbox onto the first generated crown-jewel mailbox (JobTitle -match 'Chief\|VP\|Director\|Finance\|HR'); AutoMapping off | MailboxPermission:Created (new type) | run-20261223-170720-129, Reverted=1 |
| SPO-05 | Scenarios/SPO-05-*.ps1 | Creates up to 3 lab department sites and makes up to 3 generated users site collection admins | SPOSite:Created (new type) | run-20261223-160418-967, Reverted=3; extra admins not read back |

Licence flag (2026-12-23): ENT-25A and ENT-25B passed live here only thanks to the tenant's single P2 licence; they are
reclassified as "implemented, awaiting E5-tenant validation" (see LICENSING-STATUS.md). Their evidence above stays on record.

Not on this list: ENT-10C, which was removed from the catalogue in v1.1.0 (see CHANGELOG.md).

Deviations (disclosed): IsCrownJewel is rebuilt from JobTitle because the generator never stores it; SPO-05 creates its own
sites because the generator makes none; ENT-10A, 10B, 10D and 10E are report-only/disabled policies (never enabled); ENT-24 is assertion-only.
