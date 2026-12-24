# MDO-11 - Alert policies disabled  [WILL NOT IMPLEMENT]
- Decision (operator, 2026-12-23): closed permanently. Confirmed no write path exists (system alerts cannot be programmatically disabled).
- Workload: Defender for Office 365 / Purview alerting | Checks: CISA.MS.SECURITYSUITE.4.1, 4.2, ORCA.242

## Evidence (kept)
Live run (operator, run-20261222-222652-426) and read-only diagnostics:
- `Get-ProtectionAlert | Group-Object IsSystemRule` -> True 46, False 1. The threat-management alerts are system rules.
- `Set-ProtectionAlert -Identity 'User restricted from sending email' -Disabled $true -WhatIf` -> "There is no rule matching identity". Same for the identity path, the GUID and the bare name (tried live on 10 alerts).
- Disabling system alerts appears possible only in the Defender/Purview portal; no documented cmdlet or API found.
- Alert names seen in the tenant: Email messages removed after delivery; ... from a campaign removed after delivery; ... containing malicious URL / malicious file / phish URLs removed after delivery; Messages containing malicious entity not removed after delivery; Suspicious email sending patterns detected; Tenant restricted from sending (unprovisioned) email; User restricted from sending email; Email sending limit exceeded.

## Handling
The stub in Scenarios/MDO-11-alert-policies-disabled.ps1 stays and still throws NotImplementedException. No further work.
