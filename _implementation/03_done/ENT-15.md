# ENT-15 - Weak device join settings  [DONE (PARTIAL) - implemented, not yet verified live]
(unblocked by the operator's GET of /v1.0/policies/deviceRegistrationPolicy + Microsoft Learn "Update deviceRegistrationPolicy")

## Outcome
- File: Scenarios/ENT-15-weak-device-join-settings.ps1 (`Deploy-BtENT15`).
- Reads the policy, deep-copies the updatable body, sets allowedToJoin=all, localAdmins={registeringUsers=all, enableGlobalAdmins=true}, localAdminPassword.isEnabled=false, multiFactorAuthConfiguration=notRequired, then PUTs the full body. Verified from the operator's GET that this tenant is ALREADY in that state except none -> expect a "nothing to change" no-op on this tenant.
- NEW ObjectType `DeviceRegistrationPolicy` (RevertMap + handler `DeviceRegistrationPolicy:Modified` = PUT prior). Reason: the API uses PUT with the full body, so the generic GraphResource PATCH revert would be wrong. Deviation from PATTERN: manual ledger entry (full-body PUT).
- PARTIAL: userDeviceQuota and azureADRegistration untouched.
- Permission: Policy.ReadWrite.DeviceConfiguration - added to the checklist in Public/Initialize-BadTenant365App.ps1 (grant + admin consent on the existing app).
- Assumptions to verify live: PUT accepts the deep-copied body incl. read-only fields isAdminConfigurable; the Cloud Device Administrator-equivalent app permission suffices.
