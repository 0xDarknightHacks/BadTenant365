# MDO-12 - DKIM disabled  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/MDO-12-dkim-disabled.ps1. Every DKIM signing config currently Enabled is set Enabled=false; one ledger entry per domain, NEW ObjectType `DkimSigningConfig` (RevertMap + handler Set-DkimSigningConfig -Identity <domain> @prior).
