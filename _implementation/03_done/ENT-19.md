# ENT-19 - Too many and badly formed Global Admins  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-19-too-many-and-badly-formed-global-admins.ps1 (`Deploy-BtENT19`).
- Creates `bt365-ga-extra-1..3@<initial domain>` (enabled, usageLocation US, random 24-char password from new `New-BtRandomPassword`, never logged/stored) and permanent Global Administrator assignments (role template id 62e90394-69f5-4237-9190-012177145e10, scope '/'). Ledger: EntraUser/Created, RoleAssignment/Created (existing handlers; reverse order removes assignment first). Existing users are skipped.
- PARTIAL: no licensed/mailbox-enabled admin, no service principals with secrets in top roles.
- SAFETY NOTE: this creates real Global Admin accounts in the lab tenant with passwords nobody knows; reset in the portal to use, and always revert after the exercise.
- Assumptions to verify live: $filter on userPrincipalName; roleAssignments POST body; App needs RoleManagement.ReadWrite.Directory (already in checklist).
