# MDO-02 - Unsafe allow lists  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/MDO-02-unsafe-allow-lists.ps1. Default anti-spam policy gets AllowedSenderDomains += example.com and AllowedSenders += bt365-allowed@example.com; default connection filter gets IPAllowList += 192.0.2.10 (RFC 5737 doc address) and EnableSafeList = true. Existing entries kept.
- NEW ObjectType `HostedConnectionFilterPolicy` (RevertMap + handler). HostedContentFilterPolicy handler shared with MDO-01.
- Verify live: reverting to an empty list is accepted (@() splat).
