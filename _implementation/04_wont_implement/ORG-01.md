# ORG-01 - Risky organisation-wide app settings  [WILL NOT IMPLEMENT]
- Decision (operator, 2026-12-23): closed permanently. Confirmed no documented write API for these org-wide admin-center settings.
- write_path: Graph beta | Checks: CIS.M365.1.3.4, 1.3.5

## Original reasoning (kept)
The state is "Office Store and user-owned trials open; Forms phishing scan off". These are Microsoft 365 admin center Org settings (Office Store / user-owned apps and services, Microsoft Forms). No documented Graph (v1.0 or beta) or PowerShell write API exists; the admin center uses internal, unsupported endpoints that can change. CIS.M365.1.3.4 and 1.3.5 are manual-remediation controls.

## Handling
The stub in Scenarios/ORG-01-*.ps1 stays and still throws NotImplementedException. No further work.
