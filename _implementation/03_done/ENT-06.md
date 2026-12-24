# ENT-06 - Weak session controls  [DONE - implemented, not yet verified live]
- Workload: Entra ID | write_path: Graph | risk: Medium

## Outcome
- File: Scenarios/ENT-06-weak-session-controls.ps1 (`Deploy-BtENT06`).
- Disables ENABLED CA policies applying sign-in frequency, 'never persistent' browser, or token protection (secure sign-in session).
- ObjectType: ConditionalAccessPolicy/Modified (existing handler). No RevertMap changes. Deviation: none.
- Assumptions to verify live: SessionControls.SignInFrequency / PersistentBrowser / SecureSignInSession property names and IsEnabled/Mode values.
