# EXO-06 - Open calendar and contact sharing  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/EXO-06-open-calendar-and-contact-sharing.ps1 (`Deploy-BtEXO06`). Default sharing policy Domains := '*:CalendarSharingFreeBusyDetail,ContactsSharing' (replaces the list; original list ledgered).
- NEW ObjectType `SharingPolicy` (RevertMap + handler `SharingPolicy:Modified` = Set-SharingPolicy -Identity $id @prior; ObjectId = policy name).
- Assumption to verify live: Exchange may normalise the stored Domains string (spacing) so a re-run rewrites it (harmless); default policy found via the `Default` property.
