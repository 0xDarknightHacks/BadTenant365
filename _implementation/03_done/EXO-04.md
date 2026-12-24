# EXO-04 - No external sender warning  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/EXO-04-no-external-sender-warning.ps1 (`Deploy-BtEXO04`). Set-ExternalInOutlook -Enabled $false via Invoke-BtSettingChange.
- NEW ObjectType `ExternalInOutlook` (RevertMap + handler `ExternalInOutlook:Modified` = Set-ExternalInOutlook @prior).
- Assumption to verify live: Get-ExternalInOutlook returns an object with an `Enabled` property; Set-ExternalInOutlook -Enabled accepts $true/$false without -Identity.
