# MDO-01 - Weak anti-spam policy  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/MDO-01-weak-anti-spam-policy.ps1. Default HostedContentFilterPolicy: BulkThreshold 9, Spam/HighConfidenceSpam/PhishSpam action AddXHeader, QuarantineRetentionPeriod 15, SpamZapEnabled/PhishZapEnabled off (only properties the tenant exposes, via new `Get-BtPresentProps`).
- Ledger HostedContentFilterPolicy/Modified; handler `HostedContentFilterPolicy:Modified` added (type already in RevertMap).
- PARTIAL: HighConfidencePhishAction cannot deliver; presets/custom policies outrank Default.
- Verify live: AddXHeader accepted for PhishSpamAction; parameter names.
