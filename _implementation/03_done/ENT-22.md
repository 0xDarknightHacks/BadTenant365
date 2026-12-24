# ENT-22 - Risky app credentials and URIs  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-22-risky-app-credentials-and-uris.ps1 (`Deploy-BtENT22`). New shared helper `New-BtLabApp` (creates app, ledger AppRegistration/Created, returns $null if exists/WhatIf).
- App 'BT365-risky-app': implicit grant on, http://localhost/bt365 redirect, ~2-year client secret via addPassword. Secret value is discarded, never logged/stored. Revert = existing AppRegistration:Created handler (also deletes the secret).
- PARTIAL: no wildcard redirect URI (Entra rejects), no long-lived certificate, no app management policy.
- Assumptions to verify live: web.implicitGrantSettings accepted on create; 729-day secret allowed by the tenant's credential policy.
