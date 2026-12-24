<#
    Scenario ENT-01 - Legacy authentication not blocked   [REFERENCE IMPLEMENTATION]
    Workload   : Entra ID
    Write path : Graph (identity/conditionalAccess/policies, policies/identitySecurityDefaultsEnforcementPolicy)
    Risk       : High    Status: Ready
    Vulnerable state:
      Nothing in Entra ID blocks legacy authentication clients: no enabled Conditional
      Access policy blocks them, and Security Defaults (which also block legacy auth)
      are off.
    Source checks: CIS.M365.5.2.2.3, CISA.MS.AAD.1.1, MT.1009, MT.1010, MT.1033

    Approach:
      1. Disable every ENABLED CA policy that blocks legacy clients
         (clientAppTypes exchangeActiveSync/other + grant=block).
      2. Disable Security Defaults if they are on. Without this step, a tenant with
         Security Defaults (the default for new tenants) still blocks legacy auth.
      Prior state of each is ledgered so revert restores it.

    Side effect: turning Security Defaults off also removes the tenant-wide MFA
    registration/enforcement and admin MFA they provide. That overlaps ENT-02/ENT-03
    (no MFA for admins/users) and is expected in a lab, but it means this scenario
    weakens more than legacy auth alone.

    Effect limit: Microsoft has already removed Basic (legacy) authentication for
    Exchange Online protocols service-wide (EAS, POP, IMAP, EWS, RPS, OAB, Autodiscover,
    Outlook) and is retiring it for SMTP AUTH. This scenario therefore produces the
    detectable POSTURE weakness (CIS/CISA/Maester checks fail, sign-in logs would not be
    filtered by CA), but most real legacy-auth sign-ins to Exchange Online are still
    refused by the service itself.

    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT01 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Import-Module Microsoft.Graph.Identity.SignIns -ErrorAction Stop

    # ---- 1. Conditional Access policies that block legacy clients ----
    $policies = Get-MgIdentityConditionalAccessPolicy -All -ErrorAction Stop
    $legacyBlocks = @($policies | Where-Object {
        $_.State -eq 'enabled' -and
        $_.GrantControls -and ($_.GrantControls.BuiltInControls -contains 'block') -and
        $_.Conditions.ClientAppTypes -and
        (($_.Conditions.ClientAppTypes -contains 'exchangeActiveSync') -or ($_.Conditions.ClientAppTypes -contains 'other'))
    })

    if (-not $legacyBlocks) {
        Write-BtLog "[ENT-01] No enabled legacy-auth-blocking CA policy found." 'INFO'
    }
    foreach ($p in $legacyBlocks) {
        if ($Context.WhatIf) {
            Write-BtLog "[ENT-01] WhatIf: would disable CA policy '$($p.DisplayName)'." 'INFO'
            continue
        }
        $prior = @{ state = $p.State }
        Update-MgIdentityConditionalAccessPolicy -ConditionalAccessPolicyId $p.Id -State 'disabled' -ErrorAction Stop
        Add-BtLedgerEntry -ScenarioId 'ENT-01' -Action Modified -ObjectType ConditionalAccessPolicy `
            -ObjectId $p.Id -PriorState $prior -Detail "disabled legacy-auth block '$($p.DisplayName)'" | Out-Null
        Write-BtLog "[ENT-01] Disabled legacy-auth-blocking CA policy '$($p.DisplayName)'." 'OK'
    }

    # ---- 2. Security Defaults (also block legacy auth) ----
    $sd = Get-MgPolicyIdentitySecurityDefaultEnforcementPolicy -ErrorAction Stop
    if (-not $sd.IsEnabled) {
        Write-BtLog "[ENT-01] Security Defaults already off." 'INFO'
    }
    elseif ($Context.WhatIf) {
        Write-BtLog "[ENT-01] WhatIf: would turn Security Defaults OFF (also removes their tenant-wide MFA enforcement)." 'INFO'
    }
    else {
        Update-MgPolicyIdentitySecurityDefaultEnforcementPolicy -IsEnabled:$false -ErrorAction Stop
        Add-BtLedgerEntry -ScenarioId 'ENT-01' -Action Modified -ObjectType SecurityDefaultsPolicy `
            -ObjectId 'identitySecurityDefaultsEnforcementPolicy' -PriorState @{ isEnabled = $true } `
            -Detail 'Security Defaults disabled' | Out-Null
        Write-BtLog "[ENT-01] Security Defaults turned off." 'OK'
    }

    if (-not $Context.WhatIf) {
        Write-BtLog "[ENT-01] Legacy auth no longer blocked by Entra ID. Note: Exchange Online itself has retired Basic auth for most protocols." 'INFO'
    }
}
