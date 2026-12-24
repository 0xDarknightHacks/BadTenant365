<#
    Scenario ENT-22 - Risky app credentials and URIs
    Workload   : Entra ID
    Write path : Graph (applications)
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Secrets, long-lived credentials, implicit flow, http redirect URI, no app management policy.
    Source checks: CIS.M365.5.1.5.3-5.1.5.6, MT.1002, MT.1057, MT.1198, MT.1199, MT.1289, MT.1313

    Approach: create ONE harmless app registration 'BT365-risky-app' (no permissions) with
      - implicit grant enabled (ID + access tokens),
      - an http redirect URI (http://localhost/bt365),
      - a client secret valid for ~2 years.
    The secret value is discarded immediately (never logged, ledgered or stored). Ledger:
    AppRegistration/Created; revert deletes the app (and its secret). Skipped if the app already exists.
    PARTIAL: wildcard redirect URIs (rejected by Entra for most audiences), long-lived certificates and
    app management policies are not created.
    Graph permission: Application.ReadWrite.All.
#>
function Deploy-BtENT22 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $app = New-BtLabApp -Context $Context -ScenarioId 'ENT-22' -DisplayName 'BT365-risky-app' -Body @{
        web = @{
            redirectUris          = @('http://localhost/bt365')
            implicitGrantSettings = @{ enableIdTokenIssuance = $true; enableAccessTokenIssuance = $true }
        }
    }
    if (-not $app) { return }

    $end = (Get-Date).ToUniversalTime().AddDays(729).ToString('o')
    # Live run: addPassword returned 404 right after the app was created (replication lag) -> retry.
    $secret = Invoke-BtGraphRetry -Script {
        Invoke-BtGraphJson -Method POST -Uri "/v1.0/applications/$($app.id)/addPassword" -Body @{
            passwordCredential = @{ displayName = 'BT365 long-lived lab secret'; endDateTime = $end }
        }
    }
    $secret = $null   # never keep or print the secret value
    Write-BtLog '[ENT-22] Added a ~2-year client secret (value discarded).' 'OK'
}
