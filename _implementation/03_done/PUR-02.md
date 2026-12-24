# PUR-02 - DLP missing or toothless  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/PUR-02-dlp-missing-or-toothless.ps1. Creates DLP policy 'BT365 DLP toothless' (TestWithoutNotifications, Exchange location only) + rule 'BT365 DLP toothless rule' (Credit Card Number, Low severity, no block, no user tip). Devices location not used (operator note).
- Ledger DlpCompliancePolicy/Created; handler `DlpCompliancePolicy:Created` added (type already in RevertMap). Existing real DLP policies are not weakened.
- Verify live: -ContentContainsSensitiveInformation shape; deletion of a just-created DLP policy may be refused for a while.
