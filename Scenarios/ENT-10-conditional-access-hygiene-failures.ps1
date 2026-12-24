<#
    Scenario ENT-10 - Conditional Access hygiene failures   [SPLIT - parent only]
    Workload   : Entra ID    Write path : Graph
    This catalogue entry covered five unrelated weaknesses, so it was split (operator decision 2026-12-23) into five
    single-defect scenarios. Run these instead:
      ENT-10A  policy without a break-glass exclusion        ENT-10B  policy that targets nobody
      ENT-10C  deprecated grant control                       ENT-10D  block policy left in report-only
      ENT-10E  exclusion group that is unprotected
    This parent does nothing (no write, no ledger entry); it only points to the five, so selecting it, or -All, is safe.
#>
function Deploy-BtENT10 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Write-BtLog "[ENT-10] Split into ENT-10A..ENT-10E (single-defect scenarios); this parent makes no change." 'INFO'
}
