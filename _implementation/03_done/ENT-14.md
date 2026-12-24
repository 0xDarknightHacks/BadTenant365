# ENT-14 - Open guest and self-service sign-up settings  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-14-open-guest-and-self-service-sign-up-settings.ps1 (`Deploy-BtENT14`).
- authorizationPolicy: allowInvitesFrom=everyone, guestUserRoleId=a0b1b346-4d3e-4e8b-98f8-753987be4970 (guests same as members), allowEmailVerifiedUsersToJoinOrganization=true, allowedToSignUpEmailBasedSubscriptions=true. GraphResource/Modified. No RevertMap change.
- PARTIAL: B2B domain allow/deny lists and sign-up user flows untouched.
- Assumption to verify live: the role GUID is correct for the tenant cloud (documented public-cloud value).
