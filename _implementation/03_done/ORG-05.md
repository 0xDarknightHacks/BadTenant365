# ORG-05 - Customer Lockbox off  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/ORG-05-customer-lockbox-off.ps1. Set-OrganizationConfig -CustomerLockBoxEnabled $false via Invoke-BtSettingChange; property filtered with Get-BtPresentProps (INFO no-op when not exposed). Existing OrganizationConfig handler; no RevertMap change.
