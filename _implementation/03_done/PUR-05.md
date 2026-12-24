# PUR-05 - No retention policy configured  [DONE - ASSERTION-ONLY, changes nothing]

## Outcome
- File: Scenarios/PUR-05-no-retention-policy-configured.ps1. Reads Get-RetentionCompliancePolicy; INFO if no enabled policy, WARN listing them otherwise. Never removes (data-loss risk, not faithfully restorable). No ledger, no revert type. Status will read "Deployed" though nothing changed.
