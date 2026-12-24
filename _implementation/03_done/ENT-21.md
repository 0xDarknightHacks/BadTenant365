# ENT-21 - No access reviews  [DONE - ASSERTION-ONLY, changes nothing]

## Outcome
- File: Scenarios/ENT-21-no-access-reviews.ps1 (`Deploy-BtENT21`). Read-only GET /v1.0/identityGovernance/accessReviews/definitions; INFO if none (already vulnerable), WARN listing names if some exist. Never deletes (history is unrecoverable). No ledger entries, no ObjectType, no RevertMap change.
- Deviation from PATTERN: no write/ledger by design. The scenario status will read "Deployed" although nothing changed.
- Permission: AccessReview.Read.All (added to checklist); needs Governance/P2 licence else throws a clear error.
