<#
    Scenario ENT-25A - Orphaned entitlement-management catalog resource   (split from ENT-25: "stale catalog resources")
    Workload   : Entra ID    Write path : Graph (v1.0 identityGovernance/entitlementManagement)
    Licensing  : Entra ID P2 / ID Governance (the tenant has AAD_PREMIUM_P2 x1)
    Vulnerable state:
      A catalog holds a group as a resource but NO access package uses it: a resource that was added and then never
      governed (stale / orphaned catalog resource).
    Ledger: EntraGroup/Created (group) then GraphResource/Created (the catalog). Revert deletes the catalog, then the group.
    Assumptions to verify live: v1.0 resourceRequests accepts { requestType, resource{originId,originSystem}, catalog{id} };
      the catalog can be deleted while it still holds the resource (otherwise the revert reports Failed and the resource
      must be removed first - then the scenario needs an adminRemove step).
#>
function Deploy-BtENT25A {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    New-BtEmCatalogWithGroup -Context $Context -ScenarioId 'ENT-25A' -Prefix 'BT365-ent25a' `
        -Why 'catalog resource with no access package (orphaned)' | Out-Null
}
