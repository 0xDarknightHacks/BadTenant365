# EXO-05 - Legacy and unauthenticated submission  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/EXO-05-legacy-and-unauthenticated-submission.ps1 (`Deploy-BtEXO05`). (1) Set-TransportConfig -SmtpClientAuthenticationDisabled $false; (2) Set-OrganizationConfig -RejectDirectSend $false only when the property exists.
- NEW ObjectType `TransportConfig` (RevertMap + handler `TransportConfig:Modified` = Set-TransportConfig @prior). Direct Send uses existing OrganizationConfig:Modified.
- DELIBERATELY NOT DONE: modern auth off (OAuth2ClientProfileEnabled=false) - would lock users out of Outlook sign-in in the lab.
- Assumptions to verify live: RejectDirectSend exists on this tenant (if not, that step logs INFO and skips).
