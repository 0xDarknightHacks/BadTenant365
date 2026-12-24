<#
    Scenario TMS-01 - Open external and unmanaged access   [REFERENCE IMPLEMENTATION]
    Workload   : Teams
    Write path : Teams PowerShell
    Risk       : Medium    Status: Ready
    Vulnerable state:
      Any external domain, unmanaged (consumer) Teams accounts and trial-only tenants can
      chat with users; nothing is on the blocked list.
    Source checks: CIS.M365.8.2.1-8.2.4, CISA.MS.TEAMS.2.1-2.3

    Sets on the Global tenant federation configuration:
      AllowFederatedUsers=$true, AllowedDomains=AllowAllKnownDomains, BlockedDomains cleared,
      AllowTeamsConsumer=$true, AllowTeamsConsumerInbound=$true,
      ExternalAccessWithTrialTenants=Allowed.
    AllowPublicUsers (Skype consumer) is NOT used: Microsoft retired it on 5 May 2025 and
    the parameter no longer exists in the MicrosoftTeams module.
    Prior values (including the allowed/blocked domain lists) are ledgered; revert goes
    through Restore-BtTeamsFederation.
#>
function Get-BtTeamsDomainNames {
    # Domain-pattern objects expose .Domain; fall back to the string form.
    param($Items)
    @($Items | Where-Object { $_ } | ForEach-Object { if ($_.Domain) { [string]$_.Domain } else { [string]$_ } } | Where-Object { $_ })
}

function Get-BtTeamsFederationState {
    param($Fed)
    $allowed = $Fed.AllowedDomains
    $allowedNames = @()
    $mode = 'AllowAllKnownDomains'
    if ($null -eq $allowed) { $mode = 'None' }
    elseif ("$($allowed.GetType().Name) $allowed" -notmatch 'AllowAllKnownDomains') {
        $mode = 'List'
        $allowedNames = Get-BtTeamsDomainNames $allowed.AllowedDomain
        if (-not $allowedNames) { $mode = 'None' }
    }
    $state = [ordered]@{
        AllowFederatedUsers       = [bool]$Fed.AllowFederatedUsers
        AllowTeamsConsumer        = [bool]$Fed.AllowTeamsConsumer
        AllowTeamsConsumerInbound = [bool]$Fed.AllowTeamsConsumerInbound
        AllowedDomainsMode        = $mode
        AllowedDomainsList        = $allowedNames
        BlockedDomainsList        = Get-BtTeamsDomainNames $Fed.BlockedDomains
    }
    if ($null -ne $Fed.ExternalAccessWithTrialTenants) { $state.ExternalAccessWithTrialTenants = [string]$Fed.ExternalAccessWithTrialTenants }
    $state
}

function Deploy-BtTMS01 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $fed   = Get-CsTenantFederationConfiguration -ErrorAction Stop
    $prior = Get-BtTeamsFederationState $fed

    if ($Context.WhatIf) {
        Write-BtLog "[TMS-01] WhatIf: current allowed=$($prior.AllowedDomainsMode) blocked=[$($prior.BlockedDomainsList -join ', ')] federated=$($prior.AllowFederatedUsers) consumer=$($prior.AllowTeamsConsumer)/$($prior.AllowTeamsConsumerInbound). Would allow all domains, clear blocked list, allow consumer (in/outbound) and trial tenants." 'INFO'
        return
    }

    $set = @{
        Identity                  = 'Global'
        AllowFederatedUsers       = $true
        AllowedDomains            = (New-CsEdgeAllowAllKnownDomains)
        BlockedDomains            = $null
        AllowTeamsConsumer        = $true
        AllowTeamsConsumerInbound = $true
    }
    if ($prior.Contains('ExternalAccessWithTrialTenants')) { $set.ExternalAccessWithTrialTenants = 'Allowed' }

    Set-CsTenantFederationConfiguration @set -ErrorAction Stop
    Add-BtLedgerEntry -ScenarioId 'TMS-01' -Action Modified -ObjectType CsTenantFederationConfiguration `
        -ObjectId 'Global' -PriorState $prior -Detail 'all domains allowed, blocked list cleared, consumer + trial tenants allowed' | Out-Null

    Write-BtLog "[TMS-01] Open external/unmanaged Teams access enabled." 'OK'
}

function Restore-BtTeamsFederation {
    <#
    .SYNOPSIS
        Revert helper for TMS-01: writes a ledgered federation state back.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable] $Prior)

    $set = @{ Identity = 'Global' }
    foreach ($k in 'AllowFederatedUsers','AllowTeamsConsumer','AllowTeamsConsumerInbound') {
        if ($Prior.ContainsKey($k)) { $set[$k] = [bool]$Prior[$k] }
    }
    if ($Prior.ContainsKey('ExternalAccessWithTrialTenants') -and $Prior.ExternalAccessWithTrialTenants) {
        $set.ExternalAccessWithTrialTenants = [string]$Prior.ExternalAccessWithTrialTenants
    }

    switch ($Prior.AllowedDomainsMode) {
        'AllowAllKnownDomains' { $set.AllowedDomains = New-CsEdgeAllowAllKnownDomains }
        'None'                 { $set.AllowedDomains = $null }
        'List' {
            $l = [System.Collections.Generic.List[string]]::new()
            foreach ($d in @($Prior.AllowedDomainsList)) { $l.Add([string]$d) }
            $set.AllowedDomainsAsAList = $l
        }
    }

    $blocked = @($Prior.BlockedDomainsList | Where-Object { $_ })
    $set.BlockedDomains = if ($blocked) { @($blocked | ForEach-Object { New-CsEdgeDomainPattern -Domain $_ }) } else { $null }

    Set-CsTenantFederationConfiguration @set -ErrorAction Stop
}
