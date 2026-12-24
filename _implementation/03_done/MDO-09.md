# MDO-09 - No priority account protection  [DONE - ASSERTION-ONLY, changes nothing]

## Outcome
- File: Scenarios/MDO-09-no-priority-account-protection.ps1. Reads Get-EOPProtectionPolicyRule (enabled Strict preset) and Get-UserTag (priority tags with members); WARNs if present, never changes anything. No ledger entries, no revert type.
- Reason: the vulnerable state is the tenant default; disabling a preset or untagging users unattended is not appropriate.
- Verify live: cmdlets/properties (TagName, TagMemberCount, State) exist; unreadable sources are logged INFO, not fatal. Scenario status will read "Deployed" though nothing changed.
