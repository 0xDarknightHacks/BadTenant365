<#
    Scenario EXO-01 - External auto-forwarding allowed   [REFERENCE IMPLEMENTATION]
    Workload   : Exchange Online
    Write path : Exchange Online PowerShell
    Risk       : High    Status: Ready
    Vulnerable state:
      Outbound spam policy and remote domain permit external auto-forwarding.
    Source checks: CIS.M365.6.2.1, CISA.MS.EXO.1.1

    Confirmed cmdlets (Set-HostedOutboundSpamFilterPolicy, Set-RemoteDomain);
    validate against your tenant on first run.
#>
function Deploy-BtEXO01 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $spam = Get-HostedOutboundSpamFilterPolicy -Identity Default -ErrorAction Stop
    $rd   = Get-RemoteDomain -Identity Default -ErrorAction Stop

    if ($Context.WhatIf) {
        Write-BtLog "[EXO-01] WhatIf: would set AutoForwardingMode=On and RemoteDomain AutoForwardEnabled=`$true." 'INFO'
        return
    }

    $priorSpam = @{ AutoForwardingMode = [string]$spam.AutoForwardingMode }
    Set-HostedOutboundSpamFilterPolicy -Identity Default -AutoForwardingMode On -ErrorAction Stop
    Add-BtLedgerEntry -ScenarioId 'EXO-01' -Action Modified -ObjectType HostedOutboundSpamFilterPolicy `
        -ObjectId 'Default' -PriorState $priorSpam -Detail 'AutoForwardingMode=On' | Out-Null

    $priorRd = @{ AutoForwardEnabled = [bool]$rd.AutoForwardEnabled }
    Set-RemoteDomain -Identity Default -AutoForwardEnabled $true -ErrorAction Stop
    Add-BtLedgerEntry -ScenarioId 'EXO-01' -Action Modified -ObjectType RemoteDomain `
        -ObjectId 'Default' -PriorState $priorRd -Detail 'AutoForwardEnabled=true' | Out-Null

    Write-BtLog "[EXO-01] External auto-forwarding enabled." 'OK'
}
