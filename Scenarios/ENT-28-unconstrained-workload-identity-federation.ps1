<#
    Scenario ENT-28 - Unconstrained workload identity federation
    Workload   : Entra ID
    Write path : Graph (applications/{id}/federatedIdentityCredentials)
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      A federatedIdentityCredential trusts an external issuer/subject, so an external identity can
      impersonate the app without a secret.

    Approach: create app 'BT365-federated-app' (no permissions) and add one federated credential:
    issuer https://token.actions.githubusercontent.com, subject
    repo:bt365-lab-example/bt365-demo:ref:refs/heads/main, audience api://AzureADTokenExchange.
    The GitHub organisation name is a placeholder that is not controlled by the lab; the app holds no
    permissions, so there is nothing to impersonate. Ledger: AppRegistration/Created (revert deletes the app
    and its federated credential). Skipped if the app already exists.
    Graph permission: Application.ReadWrite.All.
#>
function Deploy-BtENT28 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $app = New-BtLabApp -Context $Context -ScenarioId 'ENT-28' -DisplayName 'BT365-federated-app'
    if (-not $app) { return }

    # Live run: the POST returned 404 about a second after the app was created (directory replication lag).
    # Retry with a growing pause; any other error is raised immediately.
    $body = @{
        name        = 'bt365-external-issuer'
        issuer      = 'https://token.actions.githubusercontent.com'
        subject     = 'repo:bt365-lab-example/bt365-demo:ref:refs/heads/main'
        audiences   = @('api://AzureADTokenExchange')
        description = 'BadTenant365 lab: externally controlled issuer/subject'
    }
    for ($i = 1; $i -le 6; $i++) {
        try {
            Invoke-BtGraphJson -Method POST -Uri "/v1.0/applications/$($app.id)/federatedIdentityCredentials" -Body $body | Out-Null
            break
        }
        catch {
            if ($i -eq 6 -or "$_" -notmatch 'Request_ResourceNotFound|404') { throw }
            Start-Sleep -Seconds (3 * $i)
        }
    }
    Write-BtLog '[ENT-28] Added a federated identity credential for an external issuer/subject.' 'OK'
}
