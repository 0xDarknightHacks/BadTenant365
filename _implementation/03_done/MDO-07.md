# MDO-07 - Safe Attachments off  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/MDO-07-safe-attachments-off.ps1. (1) policy+rule 'BT365 Safe Attachments off' (Enable false, Action Allow, all accepted domains, priority 0) - ledger SafeAttachmentPolicy/Created, handler removes rule then policy; (2) Set-AtpPolicyForO365 EnableATPForSPOTeamsODB=false - NEW ObjectType `AtpPolicyForO365` (RevertMap + handler).
- Steps are independent; partial failure throws a summary.
