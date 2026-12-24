# MDO-06 - Safe Links permissive  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/MDO-06-safe-links-permissive.ps1. No editable default Safe Links policy exists, so it creates policy+rule 'BT365 Safe Links permissive' (Office/Teams/internal off, click-through on, no tracking, no URL scan) for all accepted domains at priority 0.
- Ledger SafeLinksPolicy/Created (ObjectId = name); handler removes the rule then the policy.
- Preset (Standard/Strict) policies outrank it. Verify live: AllowClickThrough, TrackClicks, EnableForInternalSenders, EnableSafeLinksForTeams parameter names (wrong name => cmdlet fails before anything is ledgered). New helper `Get-BtAcceptedDomainNames`.
