<#
    Scenario MDO-09 - No priority account protection
    Workload   : Defender for Office 365
    Write path : Exchange Online PowerShell (read-only assertion)
    Risk       : Low    Status: Verify write path    Licensing: Business Premium=No, E5=Yes
    Vulnerable state:
      No priority-account tags and no Strict preset security policy.
    Source checks: CIS.M365.2.4.1, 2.4.2

    ASSERTION-ONLY BY DESIGN. Having no priority accounts and no Strict preset is the tenant default, so
    nothing is created. If tags or an enabled Strict preset DO exist, they are reported as a WARN and left
    alone (turning off a preset or untagging users is not a change this scenario should make unattended).
    No ledger entries. Each read is tried separately; an unreadable source is logged, not fatal.
#>
function Deploy-BtMDO09 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $protected = $false
    $unreadable = @()

    try {
        $strict = @(Get-EOPProtectionPolicyRule -ErrorAction Stop | Where-Object { $_.Identity -like '*Strict*' -and $_.State -eq 'Enabled' })
        if ($strict.Count -gt 0) {
            $protected = $true
            Write-BtLog '[MDO-09] The Strict preset security policy is ENABLED; it was NOT changed. Disable it in the Defender portal if the exercise needs it off.' 'WARN'
        }
    }
    catch { $unreadable += 'preset security policy rules'; Write-BtLog "[MDO-09] Could not read preset security policy rules: $_" 'INFO' }

    try {
        # Get-User exists in both the Exchange and the Compliance session and an unqualified call resolves to the
        # Compliance copy, which has no -IsVIP (confirmed 2026-12-24). Call the Exchange copy explicitly.
        $exo = Get-BtExoModuleName
        $tagged = @(& "$exo\Get-User" -IsVIP -ResultSize Unlimited -ErrorAction Stop)
        if ($tagged.Count -gt 0) {
            $protected = $true
            Write-BtLog "[MDO-09] $($tagged.Count) priority account(s) exist (Get-User -IsVIP); they were NOT untagged." 'WARN'
        }
    }
    catch { $unreadable += 'priority accounts (Get-User -IsVIP failed)'; Write-BtLog "[MDO-09] Could not read priority accounts: $_" 'INFO' }

    if ($unreadable.Count -gt 0) {
        Write-BtLog "[MDO-09] Could not verify: $($unreadable -join '; '). Not claiming the tenant is vulnerable for those; check them in the Defender portal." 'WARN'
    }
    elseif (-not $protected) {
        Write-BtLog '[MDO-09] No priority account tags and no enabled Strict preset - tenant is already in the vulnerable state.' 'INFO'
    }
}
