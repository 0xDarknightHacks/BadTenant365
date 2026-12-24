# ENT-11 - Users can register apps and create tenants  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-11-users-can-register-apps-and-create-tenants.ps1 (`Deploy-BtENT11`).
- `Set-BtGraphSetting` PATCHes /v1.0/policies/authorizationPolicy defaultUserRolePermissions {allowedToCreateApps=true, allowedToCreateTenants=true}. ObjectType GraphResource/Modified (new generic type; PATCH-back handler added). Deviation: none.
- Assumptions to verify live: nested partial PATCH of defaultUserRolePermissions is accepted (documented behaviour); needs Policy.ReadWrite.Authorization (already in the app checklist).
