<#
    Scenario ENT-13 - Open user consent
    Workload   : Entra ID
    Write path : Graph (policies/authorizationPolicy, policies/adminConsentRequestPolicy)
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Users consent to any app; no admin consent workflow.
    Source checks: CIS.M365.5.1.5.1, 5.1.5.2, CISA.MS.AAD.5.2-5.4, EIDSCA.AP08, AP09, CP01, CP03, CP04, CR01-CR05, MT.1287

    Approach:
      1. authorizationPolicy.permissionGrantPolicyIdsAssignedToDefaultUserRole: replace any
         'ManagePermissionGrantsForSelf.*' entry with the legacy "users can consent to any app" policy
         ('ManagePermissionGrantsForSelf.microsoft-user-default-legacy'), keeping other entries.
      2. adminConsentRequestPolicy.isEnabled = false (no admin consent workflow).
    PARTIAL: group-owner consent is NOT changed (its write path is not confirmed).
    Graph permissions: Policy.ReadWrite.Authorization; step 2 needs Policy.ReadWrite.ConsentRequest, which
    is NOT in the default app permission checklist - grant it or step 2 fails (step 1 is unaffected).
#>
function Deploy-BtENT13 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $failed = @()

    try {
        $legacy = 'ManagePermissionGrantsForSelf.microsoft-user-default-legacy'
        $pol    = Invoke-BtGraphJson -Method GET -Uri '/v1.0/policies/authorizationPolicy'
        # Live run: the top-level permissionGrantPolicyIdsAssignedToDefaultUserRole is not where the tenant keeps the
        # list (it read empty, the PATCH changed nothing). The documented property is
        # defaultUserRolePermissions.permissionGrantPoliciesAssigned.
        $current = @($pol.defaultUserRolePermissions.permissionGrantPoliciesAssigned)
        $keep    = @($current | Where-Object { $_ -and ($_ -notlike 'ManagePermissionGrantsForSelf.*') })
        $desired = @($keep) + $legacy
        # Live run: the PATCH with ...-legacy returned success but the tenant kept '...allow-consent-apps' and
        # '...recommended' (neither is documented on Microsoft Learn; the documented built-ins are -low and -legacy).
        # So verify after writing instead of trusting the 2xx, and fail honestly if the service ignored it.
        Set-BtGraphSetting -Context $Context -ScenarioId 'ENT-13' -Uri '/v1.0/policies/authorizationPolicy' `
            -Label 'authorizationPolicy (user consent)' `
            -Desired @{ defaultUserRolePermissions = @{ permissionGrantPoliciesAssigned = $desired } }
        if (-not $Context.WhatIf) {
            # Live runs showed authorizationPolicy reads lagging a write by a while, so poll (up to ~80 s) before judging.
            $after = @()
            for ($i = 1; $i -le 10; $i++) {
                $after = @((Invoke-BtGraphJson -Method GET -Uri '/v1.0/policies/authorizationPolicy').defaultUserRolePermissions.permissionGrantPoliciesAssigned)
                if ($after | Where-Object { $_ -like '*-legacy' }) { break }
                Start-Sleep -Seconds 8
            }
            if (-not ($after | Where-Object { $_ -like '*-legacy' })) {
                throw "the service accepted the PATCH but did not keep $legacy (list now: $($after -join ', ')); user consent was not opened"
            }
        }
    }
    catch { $failed += "user consent: $_"; Write-BtLog "[ENT-13] user consent change failed: $_" 'ERROR' }

    try {
        Set-BtGraphSetting -Context $Context -ScenarioId 'ENT-13' -Uri '/v1.0/policies/adminConsentRequestPolicy' `
            -Label 'adminConsentRequestPolicy' -Desired @{ isEnabled = $false }
    }
    catch { $failed += "admin consent workflow: $_"; Write-BtLog "[ENT-13] admin consent workflow change failed (needs Policy.ReadWrite.ConsentRequest): $_" 'ERROR' }

    if ($failed.Count -gt 0) { throw "ENT-13 partially failed: $($failed -join '; ')" }
}
