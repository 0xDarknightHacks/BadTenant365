# ENT-09 - No named or blocked locations  [DONE (PARTIAL by design) - implemented, not yet verified live]

## Outcome
- File: Scenarios/ENT-09-no-named-or-blocked-locations.ps1 (`Deploy-BtENT09`).
- Disables ENABLED CA policies that reference named locations (include/exclude). ObjectType ConditionalAccessPolicy/Modified. No RevertMap change. Deviation: none.
- Limit: named locations themselves are NOT deleted (cannot be restored safely), so a check that only tests for their existence may still pass.
