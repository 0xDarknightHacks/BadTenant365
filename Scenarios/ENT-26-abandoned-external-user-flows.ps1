<#
    Scenario ENT-26 - Abandoned external user flows
    Workload   : Entra ID
    Write path : Graph
    Risk       : Low    Status: Verify write path
    Licensing  : Business Premium=Yes; E5=Yes
    Op note    : none
    Vulnerable state:
      Unlinked flows and identity providers, expiring credentials
    Source checks: MT.1277, MT.1278, MT.1279, MT.1280, MT.1281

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
function Deploy-BtENT26 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Write-BtLog "[ENT-26] Abandoned external user flows - not yet implemented (write path: Graph)." 'WARN'
    throw [System.NotImplementedException]::new("ENT-26 deploy logic pending write-path validation.")
}
