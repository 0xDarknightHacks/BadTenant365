<#
    Scenario ENT-15 - Weak device join settings
    Workload   : Entra ID
    Write path : Graph (policies/deviceRegistrationPolicy - updated with PUT, full body)
    Risk       : Medium    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Op note    : Directory setting only; no device needed
    Vulnerable state:
      Any user joins devices, becomes local admin; no LAPS.
    Source checks: CIS.M365.5.1.4.1-6, MT.1070, MT.1090, MT.1091

    Approach: read the policy, then PUT back the same updatable body with
      azureADJoin.allowedToJoin          = all users
      azureADJoin.localAdmins            = registering users + Global Admins are local admins
      localAdminPassword.isEnabled       = false (no LAPS)
      multiFactorAuthConfiguration       = notRequired
    The full original updatable body is ledgered as DeviceRegistrationPolicy/Modified; revert PUTs it back.
    No-op when the tenant is already in this state (a fresh tenant usually is, except possibly LAPS).
    PARTIAL: userDeviceQuota and azureADRegistration are left as they are (quota range and the
    Intune lock on registration are not confirmed).

    Source of the request shape: Microsoft Learn "Update deviceRegistrationPolicy" (PUT) and a GET from the lab tenant.
    Graph permission: Policy.ReadWrite.DeviceConfiguration (NOT in the default app permission checklist).
#>
function Deploy-BtENT15 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $uri   = '/v1.0/policies/deviceRegistrationPolicy'
    $plain = ConvertTo-BtPlainValue (Invoke-BtGraphJson -Method GET -Uri $uri)

    $orig = @{
        userDeviceQuota              = $plain.userDeviceQuota
        multiFactorAuthConfiguration = $plain.multiFactorAuthConfiguration
        azureADRegistration          = $plain.azureADRegistration
        azureADJoin                  = $plain.azureADJoin
        localAdminPassword           = $plain.localAdminPassword
    }
    $new = ConvertTo-BtPlainValue $orig    # deep copy

    $all = '#microsoft.graph.allDeviceRegistrationMembership'
    if ($new.azureADJoin) {
        $new.azureADJoin['allowedToJoin'] = @{ '@odata.type' = $all }
        $new.azureADJoin['localAdmins']   = @{ registeringUsers = @{ '@odata.type' = $all }; enableGlobalAdmins = $true }
    }
    $new['localAdminPassword']           = @{ isEnabled = $false }
    $new['multiFactorAuthConfiguration'] = 'notRequired'

    if (Test-BtSameValue $orig $new) {
        Write-BtLog '[ENT-15] Device registration policy already in the vulnerable state - nothing to change.' 'INFO'
        return
    }
    if ($Context.WhatIf) {
        Write-BtLog '[ENT-15] WhatIf: would PUT deviceRegistrationPolicy with everyone allowed to join, local admin for registering users, LAPS off, MFA not required.' 'INFO'
        return
    }

    Invoke-BtGraphJson -Method PUT -Uri $uri -Body $new | Out-Null
    Add-BtLedgerEntry -ScenarioId 'ENT-15' -Action Modified -ObjectType DeviceRegistrationPolicy -ObjectId $uri `
        -PriorState $orig -Detail 'device join opened to all, local admin for registering users, LAPS off, MFA not required' | Out-Null
    Write-BtLog '[ENT-15] Device registration policy weakened.' 'OK'
}
