# ENT-26 - Abandoned external user flows  [WILL NOT IMPLEMENT]
- Decision (operator, 2026-12-23): closed permanently. Requires real third-party identity providers to federate against; out of scope for a self-contained tool.
- write_path: Graph | Checks: MT.1277-MT.1281

## Original reasoning (kept)
Needs self-service sign-up user flows (authenticationEventsFlow) and identity providers/credentials that are then left unlinked or about to expire. Flow-type availability depends on external-ID tenant type, and creating identity providers needs real third-party credentials (not appropriate to fabricate). The scenario was never researched.

## Handling
The stub in Scenarios/ENT-26-*.ps1 stays and still throws NotImplementedException (reported as NotImplemented in a run). No further work.
