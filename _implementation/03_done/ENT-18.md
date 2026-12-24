# ENT-18 - Weak password protection  [DONE - implemented, UNCERTAIN until verified live]

## Outcome
- File: Scenarios/ENT-18-weak-password-protection.ps1 (`Deploy-BtENT18`).
- New shared helper `Set-BtDirectorySetting` (Private/Invoke-BtScenarioHelpers.ps1) sets 'Password Rule Settings' (template 5cf42378-d67d-4f36-ba46-e8b86229381d): EnableBannedPasswordCheck=false, BannedPasswordList='', LockoutThreshold=50, LockoutDurationInSeconds=10. Existing setting -> PATCH values (ledger GraphResource/Modified with original list); absent -> POST from template (ledger GraphResource/Created, revert DELETE).
- Expiry: default is already 90 days -> nothing written.
- No RevertMap change. Deviation: none.
- Assumptions to verify live (NOT confirmed from docs): template id; value names; accepted ranges for 50 / 10; POST with only four values accepted. If rejected, the run records Failed with the Graph error and the tenant is unchanged.
