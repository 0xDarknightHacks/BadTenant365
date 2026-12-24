# ORG-03 - No idle session timeout  [DONE - ASSERTION-ONLY, changes nothing]

## Outcome
- File: Scenarios/ORG-03-no-idle-session-timeout.ps1. Reads /v1.0/policies/activityBasedTimeoutPolicies; INFO if none, WARN listing names if any. No write, no ledger.
- Reason: the CIS check reads an admin-center setting with no documented write API, and an existing timeout policy cannot be deleted and faithfully restored. Status will read "Deployed" though nothing changed.
