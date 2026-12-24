# PUR-04 - Copilot and AI controls missing  [DONE - assertion-only, unblocked by operator discovery]

## Outcome
- File: Scenarios/PUR-04-copilot-and-ai-controls-missing.ps1. Reads DLP + retention policies; a policy covers AI when its Locations JSON mentions 'Copilot' (live: Workload Applications, Location Copilot.M365); enforcing = DLP Mode Enable / retention Enabled. Writes nothing.
- Operator discovery (live): one policy "Default DLP policy - Protect sensitive M365 Copilot interactions", Mode TestWithNotifications, no retention policies -> not enforcing -> already vulnerable.
