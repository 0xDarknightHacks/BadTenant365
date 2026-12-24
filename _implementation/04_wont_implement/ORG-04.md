# ORG-04 - Third-party storage in Office on the web  [WILL NOT IMPLEMENT - closed 2026-12-24]

## Decision
Closed as will-not-implement. The stub in Scenarios/ORG-04-third-party-storage-in-office-on-the-web.ps1 throws `NotImplementedException` like the other closed tickets.

## Reason (sourced)
- Microsoft Learn documents this setting only as an admin center toggle: Settings > Org settings > Services > Microsoft 365 on the web. It is on by default.
  Three Learn searches (third-party storage service principal, Exchange/Graph admin settings, an API for the "Microsoft 365 on the web" setting) found no PowerShell, Graph or other programmatic path.
- `Set-OwaMailboxPolicy -AdditionalStorageProvidersAvailable` is a different control (Outlook on the web attachments only); EXO-07 already covers it.
- The earlier implementation looked up a service principal by appId c1f33bc0-bdb4-4248-ba9f-65b2f4d5d4b3. That appId was taken from memory and is not listed on Learn.
  No service principal with that appId (or a matching name) exists in the BP or E5 test tenants, so the write path was never exercised (W in the old proof table).
- Operator report: Graph answers `NoBackingApplicationObject` when asked to create a service principal for that appId.

## Honest limit
Learn cannot prove that an undocumented path does not exist. One experiment was NOT run: flip the admin center toggle once and diff the tenant's service principals before and after.
If a service principal appears or changes, that would give the real appId and the scenario could be reopened. The default state (storage on) is already the vulnerable state, so nothing is lost for the cyber range.
