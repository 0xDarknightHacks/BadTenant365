<#
    Scenario EXO-07 - Permissive Outlook client settings
    Workload   : Exchange Online
    Write path : Exchange Online PowerShell (Set-OrganizationConfig, Set-OwaMailboxPolicy)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      Personal accounts and extra storage allowed in Outlook on the web, Bookings open, MailTips off.
    Source checks: CIS.M365.6.3.1, 6.3.2, 6.5.2, 6.5.3, 1.3.9, MT.1039, MT.1041, MT.1083

    Approach:
      1. OrganizationConfig: MailTipsAllTipsEnabled=false, MailTipsExternalRecipientsTipsEnabled=false,
         BookingsEnabled=true.
      2. Default OwaMailboxPolicy ('OwaMailboxPolicy-Default'): AdditionalStorageProvidersAvailable=true,
         PersonalAccountCalendarsEnabled=true.
    Prior values ledgered (OrganizationConfig/Modified, OwaMailboxPolicy/Modified). Each step is a no-op when
    already in that state; a property the tenant does not expose is skipped with an INFO line.
    PARTIAL: user-installed add-ins (role assignment based) are not changed.
#>
function Deploy-BtEXO07 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $failed = @()

    try {
        $org = Get-OrganizationConfig -ErrorAction Stop
        $want = @{ MailTipsAllTipsEnabled = $false; MailTipsExternalRecipientsTipsEnabled = $false; BookingsEnabled = $true }
        $desired = @{}
        foreach ($k in $want.Keys) {
            if ($org.PSObject.Properties.Name -contains $k) { $desired[$k] = $want[$k] }
            else { Write-BtLog "[EXO-07] OrganizationConfig.$k not exposed by this tenant - skipped." 'INFO' }
        }
        if ($desired.Count -gt 0) {
            Invoke-BtSettingChange -Context $Context -ScenarioId 'EXO-07' -ObjectType OrganizationConfig -ObjectId 'Org' `
                -Current $org -Desired $desired `
                -Write { param($c) Set-OrganizationConfig @c -ErrorAction Stop } `
                -Label 'organization config (MailTips, Bookings)'
        }
    }
    catch { $failed += "organization config: $_"; Write-BtLog "[EXO-07] organization config change failed: $_" 'ERROR' }

    try {
        $id  = 'OwaMailboxPolicy-Default'
        $owa = Get-OwaMailboxPolicy -Identity $id -ErrorAction Stop
        Invoke-BtSettingChange -Context $Context -ScenarioId 'EXO-07' -ObjectType OwaMailboxPolicy -ObjectId $id `
            -Current $owa -Desired @{ AdditionalStorageProvidersAvailable = $true; PersonalAccountCalendarsEnabled = $true } `
            -Write { param($c) Set-OwaMailboxPolicy -Identity $id @c -ErrorAction Stop } `
            -Label "OWA mailbox policy '$id'"
    }
    catch { $failed += "OWA policy: $_"; Write-BtLog "[EXO-07] OWA policy change failed: $_" 'ERROR' }

    if ($failed.Count -gt 0) { throw "EXO-07 partially failed: $($failed -join '; ')" }
}
