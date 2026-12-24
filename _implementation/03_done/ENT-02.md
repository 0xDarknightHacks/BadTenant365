# ENT-02 - No MFA for administrators  [DONE - implemented, not yet verified live]
- Workload: Entra ID | write_path: Graph | risk: High | Checks: CIS.M365.5.2.2.1, MT.1006, MT.1008, DISA.V-270233

## Outcome
- File: Scenarios/ENT-02-no-mfa-for-administrators.ps1 (`Deploy-BtENT02`).
- Disables ENABLED CA policies that require MFA/auth strength and cover admins (include roles, All users, or Azure management app 797f4846-...), then Security Defaults off via `Disable-BtSecurityDefaults`.
- ObjectTypes: ConditionalAccessPolicy/Modified (@{state}), SecurityDefaultsPolicy/Modified (existing handlers). No RevertMap changes.
- Deviation from PATTERN: none (uses new shared helpers from Private/Invoke-BtScenarioHelpers.ps1).
- Assumptions to verify live: SDK property names Conditions.Users.IncludeRoles/IncludeUsers, Applications.IncludeApplications, GrantControls.AuthenticationStrength. Group-targeted admin policies are not resolved. SD re-enable fails while any CA policy is enabled (revert-order limitation).
