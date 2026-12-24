<#
    Scenario PUR-01 - Unified audit log off   [REFERENCE IMPLEMENTATION]
    Workload   : Purview
    Write path : Exchange Online PowerShell (Set-AdminAuditLogConfig)
    Risk       : High (lowers visibility)    Status: Ready
    Vulnerable state:
      Unified audit log ingestion disabled - earlier compromise becomes invisible.
    Source checks: CIS.M365.3.1.1, CISA.MS.SECURITYSUITE.5.1, MT.1172

    Confirmed cmdlet (Set-AdminAuditLogConfig -UnifiedAuditLogIngestionEnabled).
    Note: this surface is reached over the Exchange Online connection.
#>
function Deploy-BtPUR01 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    # Get-/Set-AdminAuditLogConfig exist in both the Exchange Online and the Security & Compliance sessions, and an
    # unqualified call picks the Compliance copy, which reported False on a tenant whose audit log was on (the
    # Exchange copy said True). Always address the Exchange Online copy explicitly, for read and write.
    $exo = Get-BtExoModuleName
    $cfg = & "$exo\Get-AdminAuditLogConfig" -ErrorAction Stop

    if ($Context.WhatIf) {
        Write-BtLog "[PUR-01] WhatIf: UnifiedAuditLogIngestionEnabled is currently $([bool]$cfg.UnifiedAuditLogIngestionEnabled); would disable it." 'INFO'
        return
    }

    $prior = @{ UnifiedAuditLogIngestionEnabled = [bool]$cfg.UnifiedAuditLogIngestionEnabled }
    & "$exo\Set-AdminAuditLogConfig" -UnifiedAuditLogIngestionEnabled $false -ErrorAction Stop
    Add-BtLedgerEntry -ScenarioId 'PUR-01' -Action Modified -ObjectType AdminAuditLogConfig `
        -ObjectId 'Org' -PriorState $prior -Detail 'UnifiedAuditLogIngestionEnabled=false' | Out-Null

    Write-BtLog "[PUR-01] Unified audit log ingestion disabled." 'OK'
}
