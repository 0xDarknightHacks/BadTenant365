# ENT-07 - Risk-based policies missing  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-07-risk-based-policies-missing.ps1 (`Deploy-BtENT07`).
- Disables ENABLED CA policies with Conditions.SignInRiskLevels or UserRiskLevels. ObjectType ConditionalAccessPolicy/Modified (existing handler). No RevertMap change. Deviation: none.
- Limit: agent-risk policies not matched (condition property name unconfirmed).
- Assumptions to verify live: SDK property names SignInRiskLevels / UserRiskLevels.
