# ENT-28 - Unconstrained workload identity federation  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-28-unconstrained-workload-identity-federation.ps1 (`Deploy-BtENT28`).
- App 'BT365-federated-app' (no permissions) + one federatedIdentityCredential (issuer token.actions.githubusercontent.com, subject repo:bt365-lab-example/bt365-demo:ref:refs/heads/main, audience api://AzureADTokenExchange). Ledger AppRegistration/Created (revert deletes app + credential). No RevertMap change.
- Safety note: the GitHub org in the subject is a placeholder not controlled by the lab; the app has no permissions.
- Assumption to verify live: POST body accepted as written (standard documented shape).
