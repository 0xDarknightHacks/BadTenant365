# ENT-05 - No device-based access control  [DONE - implemented, not yet verified live]
- Workload: Entra ID | write_path: Graph | risk: Medium

## Outcome
- File: Scenarios/ENT-05-no-device-based-access-control.ps1 (`Deploy-BtENT05`).
- Disables ENABLED CA policies granting on compliantDevice/domainJoinedDevice/approvedApplication/compliantApplication, or blocking the 'unknownFutureValue' platform.
- ObjectType: ConditionalAccessPolicy/Modified (existing handler). No RevertMap changes. Deviation: none.
- Assumptions to verify live: platform enum value for 'unknown' is `unknownFutureValue` in Conditions.Platforms.IncludePlatforms.
