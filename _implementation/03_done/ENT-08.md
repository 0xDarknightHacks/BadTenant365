# ENT-08 - Device code and authentication transfer open  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-08-device-code-and-authentication-transfer-open.ps1 (`Deploy-BtENT08`).
- Disables ENABLED CA block policies whose Conditions.AuthenticationFlows.TransferMethods matches deviceCodeFlow|authenticationTransfer. ObjectType ConditionalAccessPolicy/Modified. No RevertMap change. Deviation: none.
- Assumption to verify live: AuthenticationFlows.TransferMethods is exposed on the SDK object (it may only appear under AdditionalProperties; if so this is a silent no-op and needs a REST read).
