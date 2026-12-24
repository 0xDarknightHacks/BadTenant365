# ENT-12 - Users can create groups and Teams  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-12-users-can-create-groups-and-teams.ps1 (`Deploy-BtENT12`).
- (1) authorizationPolicy defaultUserRolePermissions.allowedToCreateSecurityGroups=true via Set-BtGraphSetting. (2) If a 'Group.Unified' groupSetting exists with EnableGroupCreation != true, PATCH its values array; ledgered GraphResource/Modified (ObjectId /v1.0/groupSettings/<id>, PriorState @{values=[original name/value pairs]}). No setting => already open => no-op.
- No RevertMap change (GraphResource). Deviation: none (step 2 ledgers manually because the change is an array replace).
- Assumptions to verify live: groupSettings PATCH accepts the full values array; restoring a values list that lacked EnableGroupCreation removes it again.
