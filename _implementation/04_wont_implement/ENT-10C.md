# ENT-10C - CA policy using a deprecated grant control  [WILL NOT IMPLEMENT - confirmed dead end]
- Split from ENT-10 on 2026-12-23. write_path: Graph.
- Decision (operator, 2026-12-23): closed permanently.

## Reason (live-tested twice)
POST /v1.0/identity/conditionalAccess/policies with grant control 'approvedApplication' answered HTTP 400 in BOTH states:
- report-only (run-20261223-154219-334) and
- disabled (run-20261223-160418-967):
"1341: The 'Require Approved App' grant control is retired and policies using it can only be disabled or deleted."
Existing policies can be disabled; new ones cannot be created. No other deprecated grant control is known.

## Handling
The stub in Scenarios/ENT-10C-*.ps1 stays and throws NotImplementedException (reported as NotImplemented in a run). No further work.
