# ENT-03 - No MFA for users and guests  [DONE - implemented, not yet verified live]
- Workload: Entra ID | write_path: Graph | risk: High

## Outcome
- File: Scenarios/ENT-03-no-mfa-for-users-and-guests.ps1 (`Deploy-BtENT03`).
- Disables ENABLED CA policies requiring MFA/auth strength for All users or guests/external users; Security Defaults off.
- ObjectTypes: ConditionalAccessPolicy/Modified, SecurityDefaultsPolicy/Modified (existing handlers). No RevertMap changes.
- Deviation: none.
- Assumptions to verify live: Conditions.Users.IncludeGuestsOrExternalUsers property name; group-targeted policies not resolved.
