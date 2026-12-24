<#
    Scenario PUR-03 - No sensitivity labels published
    Workload   : Purview
    Write path : Security & Compliance PowerShell (New-Label)
    Risk       : Low    Status: Ready
    Vulnerable state:
      Sensitivity labels absent or never published to users.
    Source checks: CIS.M365.3.3.1, MT.1173

    Creates ONE label 'BT365-Unpublished' ("BT365 Confidential (unpublished)") and deliberately never adds it
    to a label policy, so it exists but users cannot apply it. Ledger: Label/Created (NEW revert type;
    revert Remove-Label). Existing labels and label policies are only REPORTED (INFO/WARN), never changed.
    Skipped if the label already exists.
#>
function Deploy-BtPUR03 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    try {
        $pols = @(Get-LabelPolicy -ErrorAction Stop)
        if ($pols.Count -gt 0) {
            Write-BtLog "[PUR-03] $($pols.Count) label polic(ies) already publish labels ($((@($pols) | ForEach-Object { $_.Name }) -join '; ')); they were NOT removed." 'WARN'
        }
    }
    catch { Write-BtLog "[PUR-03] Could not list label policies: $_" 'INFO' }

    $name = 'BT365-Unpublished'
    if (@(Get-Label -ErrorAction Stop | Where-Object { $_.Name -eq $name }).Count -gt 0) {
        Write-BtLog "[PUR-03] Label '$name' already exists - skipped." 'INFO'
        return
    }
    if ($Context.WhatIf) {
        Write-BtLog "[PUR-03] WhatIf: would create unpublished sensitivity label '$name'." 'INFO'
        return
    }

    New-Label -Name $name -DisplayName 'BT365 Confidential (unpublished)' `
        -Tooltip 'BadTenant365 lab: label that is never published' -ErrorAction Stop | Out-Null
    Add-BtLedgerEntry -ScenarioId 'PUR-03' -Action Created -ObjectType Label -ObjectId $name `
        -Detail 'sensitivity label, intentionally not in any label policy' | Out-Null
    Write-BtLog "[PUR-03] Created unpublished sensitivity label '$name'." 'OK'
}
