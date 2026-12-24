# TMS-02 - Anonymous users join, start and skip lobby  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/TMS-02-anonymous-users-join-start-and-skip-lobby.ps1. Global CsTeamsMeetingPolicy: AllowAnonymousUsersToStartMeeting, AutoAdmittedUsers=Everyone, AllowPSTNUsersToBypassLobby, AllowAnonymousUsersToJoinMeeting (property-filtered).
- Handler `CsTeamsMeetingPolicy:Modified` added (type already in RevertMap). Teams surface required.
- PARTIAL: tenant-wide anonymous-join switch (meeting configuration) not touched; custom assigned policies unaffected.
