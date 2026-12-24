<#
    Scenario SPO-01 - Anyone sharing for sites and OneDrive   [REFERENCE IMPLEMENTATION]
    Workload   : SharePoint/OneDrive
    Write path : SharePoint tenant settings (PnP.PowerShell or SPO module)
    Risk       : High    Status: Ready
    Vulnerable state:
      Most permissive sharing capability, open reshare, no domain/group limits;
      default links are Anyone + edit.
    Source checks: CIS.M365.7.2.3-7.2.8, CISA.MS.SHAREPOINT.1.1-1.3

    Works over either flavour via Get-/Set-BtSpoTenant (Set-PnPTenant on Linux/macOS,
    Set-SPOTenant on Windows with the SPO module). Parameter names are identical. Prior
    values are captured so revert can restore them. Validate on first run.
#>
function Deploy-BtSPO01 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $desired = @{
        SharingCapability                = 'ExternalUserAndGuestSharing'
        OneDriveSharingCapability        = 'ExternalUserAndGuestSharing'
        DefaultSharingLinkType           = 'AnonymousAccess'
        DefaultLinkPermission            = 'Edit'
        PreventExternalUsersFromResharing = $false
        SharingDomainRestrictionMode     = 'None'
        RequireAnonymousLinksExpireInDays = 0      # 0 = anonymous links never expire
    }

    if ($Context.WhatIf) {
        Write-BtLog "[SPO-01] WhatIf: would set $(($desired.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ', ')." 'INFO'
        return
    }

    $t = Get-BtSpoTenant

    # Capture only values that actually exist on the tenant object, so revert is exact.
    $prior = @{}
    foreach ($k in $desired.Keys) {
        $v = $t.$k
        if ($null -ne $v) { $prior[$k] = if ($v -is [bool] -or $v -is [int]) { $v } else { [string]$v } }
    }

    Set-BtSpoTenant -Settings $desired
    Add-BtLedgerEntry -ScenarioId 'SPO-01' -Action Modified -ObjectType SPOTenantSetting `
        -ObjectId 'Tenant' -PriorState $prior -Detail 'Anyone links + edit, external+guest sharing, open reshare, no domain limits' | Out-Null

    Write-BtLog "[SPO-01] Anyone sharing enabled tenant-wide (sites + OneDrive)." 'OK'
}
