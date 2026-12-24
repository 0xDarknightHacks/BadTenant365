# EXO-02 - Mailbox auditing weakened  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/EXO-02-mailbox-auditing-weakened.ps1 (`Deploy-BtEXO02`). Invoke-BtSettingChange: Set-OrganizationConfig -AuditDisabled $true; ObjectType OrganizationConfig/Modified (existing handler `Set-OrganizationConfig @prior`). No RevertMap change.
- PARTIAL: per-mailbox bypass and trimmed audit actions not changed (would touch specific user mailboxes).
- Assumption to verify live: property AuditDisabled on Get-OrganizationConfig; note Set-OrganizationConfig may take time to apply.
