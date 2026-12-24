# MDO-08 - Safe Documents off or bypassable  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/MDO-08-safe-documents-off-or-bypassable.ps1. Set-AtpPolicyForO365 EnableSafeDocs=false, AllowSafeDocsOpen=true; properties missing on non-E5 tenants are skipped (logged no-op). Shares ObjectType `AtpPolicyForO365` with MDO-07.
