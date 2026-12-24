<#
    Scenario MDO-07 - Safe Attachments off
    Workload   : Defender for Office 365
    Write path : Exchange Online PowerShell (New-SafeAttachmentPolicy/Rule, Set-AtpPolicyForO365)
    Risk       : High    Status: Ready
    Vulnerable state:
      Policy disabled; protection not applied to SharePoint, OneDrive or Teams.
    Source checks: CIS.M365.2.1.4, 2.1.5, CISA.MS.SECURITYSUITE.1.4, ORCA.124, 158, 227

    1. Creates policy 'BT365 Safe Attachments off' (Enable false, Action Allow) with a same-named rule for all
       accepted domains at priority 0. Ledger SafeAttachmentPolicy/Created; revert removes rule then policy.
    2. Global ATP policy: EnableATPForSPOTeamsODB = false. Prior ledgered as AtpPolicyForO365/Modified
       (NEW revert type, ObjectId = policy identity, normally 'Default').
    Each part is independent; a failure of one still lets the other run, then the scenario fails with a summary.
    Preset (Standard/Strict) policies outrank custom ones.
#>
function Deploy-BtMDO07 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $failed = @()
    $name = 'BT365 Safe Attachments off'

    try {
        if (@(Get-SafeAttachmentPolicy -ErrorAction Stop | Where-Object { $_.Name -eq $name }).Count -gt 0) {
            Write-BtLog "[MDO-07] Safe Attachments policy '$name' already exists - skipped." 'INFO'
        }
        else {
            $domains = Get-BtAcceptedDomainNames
            if ($Context.WhatIf) {
                Write-BtLog "[MDO-07] WhatIf: would create Safe Attachments policy+rule '$name' for $($domains -join ', ') (priority 0)." 'INFO'
            }
            else {
                New-SafeAttachmentPolicy -Name $name -Enable $false -Action Allow -ErrorAction Stop | Out-Null
                Add-BtLedgerEntry -ScenarioId 'MDO-07' -Action Created -ObjectType SafeAttachmentPolicy -ObjectId $name `
                    -Detail 'disabled Safe Attachments policy' | Out-Null
                New-SafeAttachmentRule -Name $name -SafeAttachmentPolicy $name -RecipientDomainIs $domains -Priority 0 -ErrorAction Stop | Out-Null
                Write-BtLog "[MDO-07] Created Safe Attachments policy and rule '$name'." 'OK'
            }
        }
    }
    catch { $failed += "policy: $_"; Write-BtLog "[MDO-07] policy step failed: $_" 'ERROR' }

    try {
        $atp = @(Get-AtpPolicyForO365 -ErrorAction Stop) | Select-Object -First 1
        $want = Get-BtPresentProps -Current $atp -ScenarioId 'MDO-07' -Label 'ATP policy for O365' -Want @{ EnableATPForSPOTeamsODB = $false }
        if ($want.Count -gt 0) {
            $aid = "$($atp.Identity)"; if (-not $aid) { $aid = 'Default' }
            Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-07' -ObjectType AtpPolicyForO365 -ObjectId $aid `
                -Current $atp -Desired $want `
                -Write { param($c) Set-AtpPolicyForO365 -Identity $aid @c -ErrorAction Stop } `
                -Label 'ATP policy for SharePoint/OneDrive/Teams'
        }
    }
    catch { $failed += "ATP for SPO/ODB/Teams: $_"; Write-BtLog "[MDO-07] ATP SPO/ODB/Teams step failed: $_" 'ERROR' }

    if ($failed.Count -gt 0) { throw "MDO-07 partially failed: $($failed -join '; ')" }
}
