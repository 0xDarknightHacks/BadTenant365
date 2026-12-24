# TMS-05 - Unrestricted apps  [WILL NOT IMPLEMENT]
- Decision (operator, 2026-12-23): closed permanently. Microsoft documents the only known cmdlet as "do not use outside the Teams admin center"; a discouraged method is not forced into the tool.
- write_path: Teams PowerShell | Checks: CIS.M365.8.4.1, CISA.MS.TEAMS.5.1-5.3

## Original reasoning (kept)
The only cmdlet for the app-permission policy is Set-CsTeamsAppPermissionPolicy, documented as intended for the Teams admin center only. The scenario state (all apps allowed) is also the tenant default, so a missing control is the normal CDX state.

## Handling
The stub in Scenarios/TMS-05-*.ps1 stays and still throws NotImplementedException. The CsTeamsAppPermissionPolicy entry in RevertMap.psd1 is left as it is. No further work.
