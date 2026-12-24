<#
    Scenario ENT-24 - Deletion safeguards missing   [ASSERTION-ONLY]
    Workload   : Entra ID    Write path : Graph beta (roleManagement/directory/resourceNamespaces/microsoft.directory/resourceActions)
    Vulnerable state:
      Critical changes are not protected actions: no Conditional Access authentication context is assigned to
      - Conditional Access policy deletion,
      - authentication methods policy update,
      - authorization policy update.
    Why assertion-only: the vulnerable state is the tenant default (nothing protected), so there is nothing to weaken,
      and protecting then un-protecting would prove nothing. The scenario READS the resource actions and reports:
        * no matching action in this tenant's catalogue       -> INFO (cannot be protected)
        * action exists but isAuthenticationContextSettable=false -> INFO (the API does not allow protecting it)
        * settable and no context assigned                    -> INFO already vulnerable
        * settable and a context IS assigned                  -> WARN (protected; this scenario does not remove protection)
      Live probe (2026-12-23, 813 actions, none protected): only the Conditional Access policy delete action is settable;
      the authorization policy actions are NOT settable; no authentication-methods-policy action was found by name.
    Coverage gap (documented, not blocked): authentication method policy update and authorization policy update cannot be
      made protected actions through this API.
#>
function Deploy-BtENT24 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $targets = @(
        @{ Label = 'Conditional Access policy deletion';   Pattern = '^microsoft\.directory-conditionalAccessPolicies-delete' },
        @{ Label = 'authentication methods policy update'; Pattern = 'authenticationMethodsPolicy|authenticationMethodPolicy' },
        @{ Label = 'authorization policy update';          Pattern = '^microsoft\.directory-authorizationPolicy-(basic|allProperties)-.*update|^microsoft\.directory-authorizationPolicy-.*update' }
    )

    $uri = '/beta/roleManagement/directory/resourceNamespaces/microsoft.directory/resourceActions?$select=id,isAuthenticationContextSettable,authenticationContextId'
    $all = [System.Collections.Generic.List[object]]::new()
    while ($uri) {
        $r = Invoke-BtGraphJson -Method GET -Uri $uri
        foreach ($a in @($r.value)) { $all.Add($a) }
        $uri = $r['@odata.nextLink']
    }

    foreach ($t in $targets) {
        $hits = @($all | Where-Object { $_.id -match $t.Pattern -and $_.id -match 'update|delete' })
        if ($hits.Count -eq 0) {
            Write-BtLog "[ENT-24] $($t.Label): no matching resource action in this tenant - it cannot be a protected action (nothing to weaken)." 'INFO'
            continue
        }
        $settable  = @($hits | Where-Object { $_.isAuthenticationContextSettable })
        if ($settable.Count -eq 0) {
            Write-BtLog "[ENT-24] $($t.Label): $($hits.Count) action(s) found, none can carry an authentication context - cannot be protected, so it is unprotected by design." 'INFO'
            continue
        }
        $protected = @($settable | Where-Object { $_.authenticationContextId })
        if ($protected.Count -eq 0) {
            Write-BtLog "[ENT-24] $($t.Label) is not a protected action (no authentication context assigned) - already vulnerable." 'INFO'
        }
        else {
            Write-BtLog "[ENT-24] $($t.Label) IS protected ($(($protected | ForEach-Object { "$($_.id)=$($_.authenticationContextId)" }) -join '; ')). This scenario is assertion-only and does not remove protection - remove it in Entra > Roles & admins > Protected actions to reach the vulnerable state." 'WARN'
        }
    }
}
