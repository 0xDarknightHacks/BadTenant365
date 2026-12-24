<#
    Scenario EXO-03 - Domain allow rules bypass filtering
    Workload   : Exchange Online
    Write path : Exchange Online PowerShell (New-TransportRule)
    Risk       : High    Status: Ready
    Vulnerable state:
      A transport rule sets SCL -1 (bypass spam filtering) for a named sender domain.
    Source checks: CIS.M365.6.2.2, MT.1043, ORCA.118.2, 118.4, 189, 189.2

    Creates the enabled transport rule 'BT365 Bypass spam filtering for example.com':
    SenderDomainIs example.com, SetSCL -1. example.com is an IANA-reserved domain nobody can send from
    in practice. Ledger: TransportRule/Created (ObjectId = rule name; revert Remove-TransportRule).
    Skipped if a rule with that name already exists.
#>
function Deploy-BtEXO03 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $name = 'BT365 Bypass spam filtering for example.com'
    $existing = @(Get-TransportRule -ErrorAction Stop | Where-Object { $_.Name -eq $name })
    if ($existing.Count -gt 0) {
        Write-BtLog "[EXO-03] Transport rule '$name' already exists - skipped." 'INFO'
        return
    }
    if ($Context.WhatIf) {
        Write-BtLog "[EXO-03] WhatIf: would create transport rule '$name' (SenderDomainIs example.com, SetSCL -1)." 'INFO'
        return
    }

    New-TransportRule -Name $name -SenderDomainIs 'example.com' -SetSCL -1 `
        -Comments 'BadTenant365 lab scenario EXO-03 - bypasses spam filtering for this domain' -ErrorAction Stop | Out-Null
    Add-BtLedgerEntry -ScenarioId 'EXO-03' -Action Created -ObjectType TransportRule -ObjectId $name `
        -Detail 'SenderDomainIs example.com -> SetSCL -1' | Out-Null
    Write-BtLog "[EXO-03] Created transport rule '$name'." 'OK'
}
