<#
    Scenario ENT-23 - Over-privileged apps and owners
    Workload   : Entra ID
    Write path : Graph (applications, servicePrincipals, appRoleAssignments)
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Application with a path to Global Admin.
    Source checks: MT.1050, MT.1051, MT.1058, MT.1063, MT.1075, MT.1186, MT.1077, MT.1078, MT.1079, MT.1226, MT.1252

    Approach: create app 'BT365-overprivileged-app' (no credentials, so it cannot be used to sign in),
    its service principal, and grant it the Microsoft Graph application permissions
    RoleManagement.ReadWrite.Directory (9e3f62cf-ca93-4989-b6ce-bf83c28f9fe8) and
    Application.ReadWrite.All (1bfefb4e-e0b5-418b-a88f-73c46d2cc8e9) - both are escalation paths to
    Global Admin. Ledger: AppRegistration/Created, then DirectoryObject/Created (the service principal);
    revert removes the service principal (and its grants) and then the app.
    PARTIAL: owners on privileged apps, tenant-wide mailbox rights and 'assignment required' are not changed.
    Graph permissions: Application.ReadWrite.All AND AppRoleAssignment.ReadWrite.All (latter not in the
    original checklist; added to Initialize-BadTenant365App).
#>
function Deploy-BtENT23 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $app = New-BtLabApp -Context $Context -ScenarioId 'ENT-23' -DisplayName 'BT365-overprivileged-app'
    if (-not $app) { return }

    $graphSp = Invoke-BtGraphJson -Method GET -Uri ("/v1.0/servicePrincipals?`$filter=appId eq '00000003-0000-0000-c000-000000000000'&`$select=id")
    $graphId = @($graphSp.value)[0].id
    if (-not $graphId) { throw 'Microsoft Graph service principal not found in the tenant.' }

    # Live run: creating the service principal failed with NoBackingApplicationObject straight after the app was
    # created (replication lag) -> retry.
    $sp = Invoke-BtGraphRetry -Script { Invoke-BtGraphJson -Method POST -Uri '/v1.0/servicePrincipals' -Body @{ appId = $app.appId } }
    Add-BtLedgerEntry -ScenarioId 'ENT-23' -Action Created -ObjectType DirectoryObject -ObjectId $sp.id `
        -Detail 'service principal for BT365-overprivileged-app' | Out-Null

    $roles = @('9e3f62cf-ca93-4989-b6ce-bf83c28f9fe8', '1bfefb4e-e0b5-418b-a88f-73c46d2cc8e9')
    $failed = @()
    foreach ($r in $roles) {
        try {
            Invoke-BtGraphRetry -Script {
                Invoke-BtGraphJson -Method POST -Uri "/v1.0/servicePrincipals/$($sp.id)/appRoleAssignments" -Body @{
                    principalId = $sp.id
                    resourceId  = $graphId
                    appRoleId   = $r
                }
            } | Out-Null
            Write-BtLog "[ENT-23] Granted Graph app role $r to BT365-overprivileged-app." 'OK'
        }
        catch {
            $failed += "${r}: $_"
            Write-BtLog "[ENT-23] could not grant app role ${r}: $_" 'ERROR'
        }
    }
    if ($failed.Count -gt 0) { throw "ENT-23 partially failed (needs AppRoleAssignment.ReadWrite.All): $($failed -join '; ')" }
}
