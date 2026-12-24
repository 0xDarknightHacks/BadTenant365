# ENT-23 - Over-privileged apps and owners  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-23-over-privileged-apps-and-owners.ps1 (`Deploy-BtENT23`).
- App 'BT365-overprivileged-app' (no credentials) + service principal + Graph app roles RoleManagement.ReadWrite.Directory (9e3f62cf-...) and Application.ReadWrite.All (1bfefb4e-...) granted via appRoleAssignments. Ledger: AppRegistration/Created, DirectoryObject/Created (SP); reverse removes SP (grants cascade) then app. Existing handlers; no RevertMap change.
- PARTIAL: owners on privileged apps, tenant-wide mailbox rights, assignment-required not changed.
- Permission gap: needs Graph AppRoleAssignment.ReadWrite.All (added to the checklist); without it the grants fail and the run reports Failed (app + SP remain ledgered and revertible).
- Assumption to verify live: the two appRole GUIDs are correct for Microsoft Graph (well-known values from memory, not re-checked against docs in this session).
