# ENT-17 - MFA fatigue protections off  [DONE (PARTIAL) - implemented, not yet verified live]
(unblocked by the operator's GET of the MicrosoftAuthenticator configuration + Microsoft Learn update page)

## Outcome
- File: Scenarios/ENT-17-mfa-fatigue-protections-off.ps1 (`Deploy-BtENT17`).
- PATCH MicrosoftAuthenticator config: featureSettings.displayAppInformationRequiredState and displayLocationInformationRequiredState -> state=disabled (full target objects re-sent). Operator's GET showed both at state 'default', so a real change is expected.
- ObjectType AuthenticationMethodsPolicy/Modified, ObjectId 'MicrosoftAuthenticator', priorState = original full featureSettings sub-objects; existing handler (added in ENT-16) PATCHes back with @odata.type. Deviation: manual ledger so the prior keeps the full objects.
- PARTIAL: number matching is no longer exposed (Microsoft-enforced); reportSuspiciousActivitySettings is not in the v1.0 policy - neither changed.
- Assumption to verify live: state 'disabled' is accepted for these two settings.
