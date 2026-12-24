<#
    Scenario ORG-04 - Third-party storage in Office on the web
    Workload   : Entra ID
    Write path : none documented
    Status     : WILL NOT IMPLEMENT (closed 2026-12-24)
    Source checks: CIS.M365.1.3.7

    Third-party storage in Microsoft 365 on the web is ON by default. Microsoft Learn documents only an admin
    center toggle for it (Settings > Org settings > Services > Microsoft 365 on the web) and no PowerShell, Graph or
    other programmatic way to change it. The earlier service-principal approach used an appId taken from memory that
    Learn does not list, and no such service principal exists in either test tenant, so it could never be exercised.
    Not proven impossible (Learn cannot prove an undocumented path does not exist); see
    _implementation/04_wont_implement/ORG-04.md. The tenant default (on) is already the vulnerable state.
#>
function Deploy-BtORG04 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    throw [System.NotImplementedException]::new('ORG-04: no documented programmatic write path (admin center toggle only); closed as will-not-implement.')
}
