# ENT-04 - No phishing-resistant MFA  [DONE - implemented, not yet verified live]
- Workload: Entra ID | write_path: Graph | risk: Medium

## Outcome
- File: Scenarios/ENT-04-no-phishing-resistant-mfa.ps1 (`Deploy-BtENT04`).
- Disables every ENABLED CA policy whose grant uses an authentication strength. Security Defaults untouched.
- ObjectType: ConditionalAccessPolicy/Modified (existing handler). No RevertMap changes. Deviation: none.
- Assumption to verify live: GrantControls.AuthenticationStrength is populated by Get-MgIdentityConditionalAccessPolicy (otherwise policies using only a strength would be missed).
