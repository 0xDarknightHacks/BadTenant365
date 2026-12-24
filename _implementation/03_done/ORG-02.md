# ORG-02 - Public groups and enabled shared-mailbox sign-in  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/ORG-02-public-groups-and-enabled-shared-mailbox-sign-in.ps1. (1) Creates public M365 group 'BT365-public-group' (ledger EntraGroup/Created, existing handler); (2) enables the account of every shared mailbox that is disabled (Set-BtGraphSetting on /v1.0/users/<id>, GraphResource/Modified).
- Existing groups are not made public. Shared-mailbox accounts have no known password.
- Verify live: group creation under app-only auth; shared mailboxes' ExternalDirectoryObjectId; if none exist, that part is an INFO no-op.
