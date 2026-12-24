# PUR-03 - No sensitivity labels published  [DONE (PARTIAL) - implemented, not yet verified live]

## Outcome
- File: Scenarios/PUR-03-no-sensitivity-labels-published.ps1. Creates label 'BT365-Unpublished' with no label policy (exists but unpublished). Existing label policies are only reported (WARN), never removed.
- NEW ObjectType `Label` (RevertMap + handler Label:Created = Remove-Label).
- Verify live: New-Label parameters (-Name, -DisplayName, -Tooltip).
