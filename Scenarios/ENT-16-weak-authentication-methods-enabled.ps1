<#
    Scenario ENT-16 - Weak authentication methods enabled
    Workload   : Entra ID
    Write path : Graph (policies/authenticationMethodsPolicy/authenticationMethodConfigurations)
    Risk       : Medium    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      SMS, voice and email OTP on; FIDO2 off; no TAP limits.
    Source checks: CIS.M365.5.2.3.5, 5.2.3.7, CISA.MS.AAD.3.4, 3.5, EIDSCA.AG01, AS04, AT01, AT02, AV01, AF01-AF06, MT.1067

    Sets state=enabled on Sms, Voice and Email, and state=disabled on Fido2. The prior state of each
    configuration is ledgered as AuthenticationMethodsPolicy/Modified (ObjectId = configuration id);
    revert PATCHes it back (the handler adds the required @odata.type).
    PARTIAL: Temporary Access Pass lifetime/usage limits are not changed (valid combinations unconfirmed).
    Assumption to verify live: enabling Sms/Voice/Email with their existing include targets is accepted.
    Graph permission: Policy.ReadWrite.AuthenticationMethod.
#>
function Deploy-BtENT16 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $base    = '/v1.0/policies/authenticationMethodsPolicy/authenticationMethodConfigurations'
    $targets = @(
        @{ Id = 'Sms';   State = 'enabled' },
        @{ Id = 'Voice'; State = 'enabled' },
        @{ Id = 'Email'; State = 'enabled' },
        @{ Id = 'Fido2'; State = 'disabled' }
    )
    $failed = @()

    foreach ($t in $targets) {
        $id = $t.Id
        try {
            $cur   = Invoke-BtGraphJson -Method GET -Uri "$base/$id"
            $write = { param($c) $c['@odata.type'] = Get-BtAuthMethodODataType $id; Invoke-BtGraphJson -Method PATCH -Uri "$base/$id" -Body $c | Out-Null }
            Invoke-BtSettingChange -Context $Context -ScenarioId 'ENT-16' -ObjectType AuthenticationMethodsPolicy -ObjectId $id `
                -Current $cur -Desired @{ state = $t.State } -Write $write -Label "authentication method '$id'"
        }
        catch {
            $failed += "${id}: $_"
            Write-BtLog "[ENT-16] could not change authentication method '$id': $_" 'ERROR'
        }
    }

    if ($failed.Count -gt 0) { throw "ENT-16 partially failed: $($failed -join '; ')" }
}
