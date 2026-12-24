<#
    Scenario ENT-17 - MFA fatigue protections off
    Workload   : Entra ID
    Write path : Graph (authenticationMethodConfigurations/MicrosoftAuthenticator)
    Risk       : High    Status: Ready (write path confirmed from Microsoft Learn + a GET from the lab tenant)
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Authenticator context (app name, location) shown in sign-in prompts is disabled.
    Source checks: CIS.M365.5.2.3.1, 5.2.3.6, 5.2.3.10, CISA.MS.AAD.3.3, EIDSCA.AG02, AG03, AM01-AM04, AM06, AM07, AM09, AM10

    Approach: PATCH the MicrosoftAuthenticator configuration, setting featureSettings
    displayAppInformationRequiredState and displayLocationInformationRequiredState to state=disabled
    (full include/exclude targets are re-sent unchanged). The ORIGINAL full objects are ledgered as
    AuthenticationMethodsPolicy/Modified (ObjectId 'MicrosoftAuthenticator'); revert PATCHes them back.
    PARTIAL: number matching is not exposed any more (Microsoft enforces it) and the suspicious-activity
    reporting setting is not part of the v1.0 policy, so neither is changed.
    Graph permission: Policy.ReadWrite.AuthenticationMethod.
#>
function Deploy-BtENT17 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $id    = 'MicrosoftAuthenticator'
    $uri   = "/v1.0/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/$id"
    $plain = ConvertTo-BtPlainValue (Invoke-BtGraphJson -Method GET -Uri $uri)
    $fs    = $plain.featureSettings

    $names = @('displayAppInformationRequiredState', 'displayLocationInformationRequiredState')
    $need  = @($names | Where-Object { $fs -and $fs[$_] -and ("$($fs[$_].state)" -ine 'disabled') })

    if ($need.Count -eq 0) {
        Write-BtLog '[ENT-17] Authenticator context settings already disabled (or not present) - nothing to change.' 'INFO'
        return
    }
    if ($Context.WhatIf) {
        Write-BtLog "[ENT-17] WhatIf: would set state=disabled on: $($need -join ', ')" 'INFO'
        return
    }

    $priorFs = @{}
    $newFs   = @{}
    foreach ($n in $need) {
        $priorFs[$n] = ConvertTo-BtPlainValue $fs[$n]
        $copy = ConvertTo-BtPlainValue $fs[$n]
        $copy['state'] = 'disabled'
        $newFs[$n] = $copy
    }

    Invoke-BtGraphJson -Method PATCH -Uri $uri -Body @{
        '@odata.type'   = (Get-BtAuthMethodODataType $id)
        featureSettings = $newFs
    } | Out-Null

    Add-BtLedgerEntry -ScenarioId 'ENT-17' -Action Modified -ObjectType AuthenticationMethodsPolicy -ObjectId $id `
        -PriorState @{ featureSettings = $priorFs } -Detail "disabled: $($need -join ', ')" | Out-Null
    Write-BtLog "[ENT-17] Authenticator context disabled: $($need -join ', ')" 'OK'
}
