<#
    Scenario PUR-02 - DLP missing or toothless
    Workload   : Purview
    Write path : Security & Compliance PowerShell (New-DlpCompliancePolicy / New-DlpComplianceRule)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      DLP in test mode, narrow locations, no block action and no user tip.
    Source checks: CIS.M365.3.2.1, 3.2.2, CISA.MS.SECURITYSUITE.3.1-3.5
    Operator note: skip the Devices location and CISA.MS.SECURITYSUITE.3.5.

    Creates DLP policy 'BT365 DLP toothless': mode TestWithoutNotifications, Exchange location only (narrow),
    one rule 'BT365 DLP toothless rule' that detects Credit Card Number (min count 1), reports at Low severity,
    and has NO block action and NO user notification/tip. Devices location is deliberately not used.
    Ledger: DlpCompliancePolicy/Created (ObjectId = policy name; revert Remove-DlpCompliancePolicy, which
    removes its rule). If the rule step fails the policy stays ledgered and the scenario throws.
    Skipped if the policy already exists. Existing real DLP policies are NOT weakened.
    Assumption to verify live: -ContentContainsSensitiveInformation hashtable shape; DLP policies can take
    time to distribute, and a very recent policy may refuse deletion for a while.
#>
function Deploy-BtPUR02 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $name = 'BT365 DLP toothless'
    if (@(Get-DlpCompliancePolicy -ErrorAction Stop | Where-Object { $_.Name -eq $name }).Count -gt 0) {
        Write-BtLog "[PUR-02] DLP policy '$name' already exists - skipped." 'INFO'
        return
    }
    if ($Context.WhatIf) {
        Write-BtLog "[PUR-02] WhatIf: would create test-mode, Exchange-only DLP policy '$name' with a non-blocking rule." 'INFO'
        return
    }

    New-DlpCompliancePolicy -Name $name -Mode TestWithoutNotifications -ExchangeLocation All `
        -Comment 'BadTenant365 lab scenario PUR-02 - test mode, no enforcement' -ErrorAction Stop | Out-Null
    Add-BtLedgerEntry -ScenarioId 'PUR-02' -Action Created -ObjectType DlpCompliancePolicy -ObjectId $name `
        -Detail 'DLP policy in test mode, Exchange only' | Out-Null

    New-DlpComplianceRule -Name "$name rule" -Policy $name `
        -ContentContainsSensitiveInformation @(@{ Name = 'Credit Card Number'; minCount = '1' }) `
        -ReportSeverityLevel Low -ErrorAction Stop | Out-Null

    Write-BtLog "[PUR-02] Created toothless DLP policy '$name' (test mode, Exchange only, no block, no user tip)." 'OK'
}
