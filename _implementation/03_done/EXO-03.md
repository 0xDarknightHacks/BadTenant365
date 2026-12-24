# EXO-03 - Domain allow rules bypass filtering  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/EXO-03-domain-allow-rules-bypass-filtering.ps1 (`Deploy-BtEXO03`). New-TransportRule 'BT365 Bypass spam filtering for example.com' (SenderDomainIs example.com, SetSCL -1). ObjectType TransportRule/Created, ObjectId = rule name (existing handler Remove-TransportRule). No RevertMap change. Skipped if the rule exists.
- Assumption to verify live: -SetSCL -1 binds as an int; rule creation allowed for the app's Exchange role.
