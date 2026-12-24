<#
    Scenario ENT-21 - No access reviews
    Workload   : Entra ID
    Write path : Graph (read-only: identityGovernance/accessReviews/definitions)
    Risk       : Low    Status: Ready
    Licensing  : Business Premium=Yes (1 P2 user); E5=Yes
    Vulnerable state:
      Guest and privileged-role access reviews absent.
    Source checks: CIS.M365.5.3.2, CIS.M365.5.3.3

    ASSERTION-ONLY BY DESIGN. A tenant has no access reviews unless someone creates them, so the
    vulnerable state is the default. Deleting existing reviews would destroy history that cannot be
    restored, so this scenario never deletes anything and writes no ledger entries. It reports whether
    the tenant is already in the vulnerable state and, if reviews exist, lists them as a warning.
    Graph permission: AccessReview.Read.All.
#>
function Deploy-BtENT21 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    try {
        $defs = Invoke-BtGraphJson -Method GET -Uri '/v1.0/identityGovernance/accessReviews/definitions'
    }
    catch {
        throw "Could not read access review definitions (needs AccessReview.Read.All and Entra ID Governance/P2): $_"
    }

    $names = @(@($defs.value) | ForEach-Object { $_.displayName } | Where-Object { $_ })
    if ($names.Count -eq 0) {
        Write-BtLog '[ENT-21] No access reviews exist - tenant is already in the vulnerable state.' 'INFO'
    }
    else {
        Write-BtLog "[ENT-21] $($names.Count) access review(s) exist and were NOT deleted: $($names -join '; '). Remove them manually in the portal if the exercise needs none." 'WARN'
    }
}
