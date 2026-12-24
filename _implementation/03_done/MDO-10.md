# MDO-10 - Teams ZAP and user reporting off  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/MDO-10-teams-zap-and-user-reporting-off.ps1. (1) Set-TeamsProtectionPolicy ZapEnabled=false; (2) Set-CsTeamsMessagingPolicy Global AllowSecurityEndUserReporting=false; (3) Set-ReportSubmissionPolicy ReportChatMessageEnabled / ReportChatMessageToCustomizedAddressEnabled = false.
- NEW ObjectTypes `TeamsProtectionPolicy`, `CsTeamsMessagingPolicy`; handler added for existing `ReportSubmissionPolicy`.
- YAML status was "Verify write path": cmdlet names come from memory, not checked against Learn. Verify live, especially that Set-ReportSubmissionPolicy accepts -Identity. A bad name fails visibly and the steps are independent.
- Needs both Exchange and Teams connections (orchestrator derives them from the YAML write_path).
