<#
    Scenario ENT-25 - Broken access packages and dynamic groups   [SPLIT - parent only]
    Workload   : Entra ID    Write path : Graph
    This catalogue entry covered three weaknesses (stale catalog resources, direct members in governed groups, risky
    dynamic rules), so it was split (operator decision 2026-12-23) into single-defect scenarios:
      ENT-25A  orphaned catalog resource            ENT-25B  direct member in a governed group
      ENT-25C  dynamic group with an all-users rule
    This parent does nothing (no write, no ledger entry); it only points to the three.
#>
function Deploy-BtENT25 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Write-BtLog "[ENT-25] Split into ENT-25A..ENT-25C (single-defect scenarios); this parent makes no change." 'INFO'
}
