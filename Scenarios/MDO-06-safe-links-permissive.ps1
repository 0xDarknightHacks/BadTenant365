<#
    Scenario MDO-06 - Safe Links permissive
    Workload   : Defender for Office 365
    Write path : Exchange Online PowerShell (New-SafeLinksPolicy / New-SafeLinksRule)
    Risk       : High    Status: Ready
    Vulnerable state:
      Click-through allowed, not applied to Office, Teams or internal mail, clicks not tracked.
    Source checks: CIS.M365.2.1.1, CISA.MS.SECURITYSUITE.7.1-7.3, ORCA.105, 113, 156, 179, 226, 236-239

    Safe Links has no editable default policy, so the weakness is created as an override: policy
    'BT365 Safe Links permissive' (email on, but Office/Teams/internal off, click-through allowed, no click
    tracking, no URL scanning) plus a rule of the same name for ALL accepted domains at priority 0.
    Ledger: SafeLinksPolicy/Created (ObjectId = policy name); revert removes the rule then the policy.
    Skipped if the policy already exists.
    Note: Standard/Strict PRESET policies outrank custom ones; if presets are on they still win.
    Assumptions to verify live: parameter names AllowClickThrough, TrackClicks, EnableForInternalSenders,
    EnableSafeLinksForTeams exist on this tenant (a wrong name makes the cmdlet fail visibly, nothing is ledgered).
#>
function Deploy-BtMDO06 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $name = 'BT365 Safe Links permissive'
    if (@(Get-SafeLinksPolicy -ErrorAction Stop | Where-Object { $_.Name -eq $name }).Count -gt 0) {
        Write-BtLog "[MDO-06] Safe Links policy '$name' already exists - skipped." 'INFO'
        return
    }
    $domains = Get-BtAcceptedDomainNames
    if ($Context.WhatIf) {
        Write-BtLog "[MDO-06] WhatIf: would create Safe Links policy+rule '$name' for $($domains -join ', ') (priority 0)." 'INFO'
        return
    }

    New-SafeLinksPolicy -Name $name `
        -EnableSafeLinksForEmail $true -EnableSafeLinksForOffice $false -EnableSafeLinksForTeams $false `
        -EnableForInternalSenders $false -ScanUrls $false -DeliverMessageAfterScan $false `
        -AllowClickThrough $true -TrackClicks $false -ErrorAction Stop | Out-Null
    Add-BtLedgerEntry -ScenarioId 'MDO-06' -Action Created -ObjectType SafeLinksPolicy -ObjectId $name `
        -Detail 'permissive Safe Links policy' | Out-Null

    New-SafeLinksRule -Name $name -SafeLinksPolicy $name -RecipientDomainIs $domains -Priority 0 -ErrorAction Stop | Out-Null
    Write-BtLog "[MDO-06] Created Safe Links policy and rule '$name' for $($domains.Count) domain(s)." 'OK'
}
