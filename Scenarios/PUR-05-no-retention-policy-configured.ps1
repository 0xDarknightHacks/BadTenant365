<#
    Scenario PUR-05 - No retention policy configured
    Workload   : Purview
    Write path : Security & Compliance PowerShell (read-only: Get-RetentionCompliancePolicy)
    Risk       : High    Status: Verify write path
    Vulnerable state:
      No retention policy covers Exchange, OneDrive or Teams, so content can be permanently deleted before
      an investigation.
    Source checks: (none mapped)

    ASSERTION-ONLY BY DESIGN. "No retention policy" is the tenant default. Deleting existing retention policies
    is a data-loss action (items they preserve become deletable), and a deleted policy cannot be restored
    faithfully, so this scenario never removes anything. It reports INFO when no enabled policy exists and a
    WARN listing the enabled policies otherwise. No ledger entries.
#>
function Deploy-BtPUR05 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $pols = @(Get-RetentionCompliancePolicy -ErrorAction Stop | Where-Object { $_.Enabled -ne $false })
    if ($pols.Count -eq 0) {
        Write-BtLog '[PUR-05] No enabled retention policy exists - tenant is already in the vulnerable state.' 'INFO'
    }
    else {
        Write-BtLog "[PUR-05] $($pols.Count) enabled retention polic(ies) exist and were NOT removed: $((@($pols) | ForEach-Object { $_.Name }) -join '; '). Remove or disable them manually if the exercise needs none." 'WARN'
    }
}
