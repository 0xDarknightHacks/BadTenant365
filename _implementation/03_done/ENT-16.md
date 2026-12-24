# ENT-16 - Weak authentication methods enabled  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-16-weak-authentication-methods-enabled.ps1 (`Deploy-BtENT16`).
- For Sms/Voice/Email -> state=enabled, Fido2 -> state=disabled, via Invoke-BtSettingChange; PATCH adds @odata.type from new helper Get-BtAuthMethodODataType.
- ObjectType: AuthenticationMethodsPolicy/Modified, ObjectId = configuration id (e.g. Sms). RevertMap entry already existed (ModifiedUndo text refined). NEW handler `AuthenticationMethodsPolicy:Modified` in Invoke-BtRevertEntry.ps1 (PATCH prior + @odata.type).
- PARTIAL: TAP lifetime/usage limits not changed.
- Assumptions to verify live: PATCH with {@odata.type, state} alone is accepted (no includeTargets needed); enabling Sms with empty include targets may be rejected or have no effect.
