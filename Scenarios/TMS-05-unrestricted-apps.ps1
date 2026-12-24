<#
    Scenario TMS-05 - Unrestricted apps
    Workload   : Teams
    Write path : Teams PowerShell
    Risk       : Medium    Status: Verify write path
    Licensing  : Business Premium=Yes; E5=Yes
    Op note    : none
    Vulnerable state:
      All Microsoft, third-party and custom apps allowed
    Source checks: CIS.M365.8.4.1, CISA.MS.TEAMS.5.1, CISA.MS.TEAMS.5.2, CISA.MS.TEAMS.5.3

    STATUS: STUB - deploy logic pending write-path validation against a live CDX tenant.
    To implement:
      1. Perform the documented write for this workload surface (see Write path above).
      2. Record every change with Add-BtLedgerEntry:
           -Action Created  (object did not exist; revert deletes it), or
           -Action Modified (object existed; pass -PriorState so revert can restore it).
         Use an -ObjectType that exists in Private/RevertMap.psd1.
      3. Honour $Context.WhatIf (log intended change, make no write) when it is $true.
      4. Delete the NotImplementedException throw below.
#>
function Deploy-BtTMS05 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Write-BtLog "[TMS-05] Unrestricted apps - not yet implemented (write path: Teams PowerShell)." 'WARN'
    throw [System.NotImplementedException]::new("TMS-05 deploy logic pending write-path validation.")
}
