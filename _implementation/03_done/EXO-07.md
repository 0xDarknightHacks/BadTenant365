# EXO-07 - Permissive Outlook client settings  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/EXO-07-permissive-outlook-client-settings.ps1 (`Deploy-BtEXO07`). OrganizationConfig MailTipsAllTipsEnabled=false, MailTipsExternalRecipientsTipsEnabled=false, BookingsEnabled=true (each only if exposed); default OwaMailboxPolicy AdditionalStorageProvidersAvailable=true, PersonalAccountCalendarsEnabled=true.
- NEW ObjectType `OwaMailboxPolicy` (RevertMap + handler `OwaMailboxPolicy:Modified` = Set-OwaMailboxPolicy -Identity $id @prior). OrganizationConfig uses the existing handler.
- PARTIAL: user-installed add-ins not changed.
- Assumptions to verify live: property names above; policy identity 'OwaMailboxPolicy-Default'.
