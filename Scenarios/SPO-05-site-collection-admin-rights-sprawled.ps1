<#
    Scenario SPO-05 - Site collection admin rights sprawled
    Workload   : SharePoint/OneDrive    Write path : SharePoint module (PnP on Linux/macOS; SPO on Windows, unexercised)
    Risk       : Medium
    Vulnerable state:
      Several ordinary users are site collection administrators on several department sites.
    Data source: generated users from New-BadTenant365Company (alias pattern first.last<number>). The generator creates NO
      SharePoint sites (departments are plain security groups), so this scenario CREATES up to 3 lab department sites
      itself: https://<tenant>.sharepoint.com/sites/bt365-<department>, titled 'BT365 <Department>' (classic team site
      template STS#3, no Microsoft 365 group). Operator decision 2026-12-23: 2-3 generated users as admins on 2-3 sites.
    Selection (deterministic): departments sorted by name, first 3 (at least 2 needed); the first user of each department
      (by UPN) is an admin; every site gets every selected admin (the first one is the primary owner).
    Prerequisite: New-BadTenant365Company -Provision first. Without it: WARN, nothing changed.
    Ledger: SPOSite/Created per site (ObjectId = URL). Revert deletes the site (skipping the recycle bin), which removes
      the admins with it. No existing site is touched.
    Assumptions to verify live: New-PnPTenantSite -Template STS#3 -TimeZone 4 -Wait works app-only; Set-PnPTenantSite -Owners
      accepts a string array and ADDS administrators.
#>
function Deploy-BtSPO05 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $org = $Context.Config.organization
    if (-not $org) { throw 'SPO-05: config "organization" (tenant domain) is required to build the site URLs.' }
    $tenant = ($org -split '\.')[0]

    $r = Invoke-BtGraphJson -Method GET -Uri "/v1.0/users?`$select=userPrincipalName,department&`$top=999"
    $gen = @($r.value | Where-Object { $_.userPrincipalName -match '^[a-z]+\.[a-z]+\d+@' -and $_.department } | Sort-Object { $_.userPrincipalName })
    $byDept = @($gen | Group-Object { $_.department } | Sort-Object Name | Select-Object -First 3)
    if ($byDept.Count -lt 2) {
        Write-BtLog "[SPO-05] Needs generated company users in at least 2 departments (found $($byDept.Count)). Run New-BadTenant365Company -Provision first. Nothing changed." 'WARN'
        return
    }
    $admins = @($byDept | ForEach-Object { ($_.Group | Select-Object -First 1).userPrincipalName })

    $failed = @()
    foreach ($d in $byDept) {
        $slug  = ($d.Name -replace '[^A-Za-z0-9]', '').ToLower()
        $url   = "https://$tenant.sharepoint.com/sites/bt365-$slug"
        $title = "BT365 $($d.Name)"

        if (Get-BtSpoSite -Url $url) {
            Write-BtLog "[SPO-05] site $url already exists - skipped." 'INFO'
            continue
        }
        if ($Context.WhatIf) {
            Write-BtLog "[SPO-05] WhatIf: would create site '$title' ($url) and make $($admins -join ', ') its site collection administrators." 'INFO'
            continue
        }
        try {
            New-BtSpoSite -Url $url -Title $title -Owner $admins[0]
            Add-BtLedgerEntry -ScenarioId 'SPO-05' -Action Created -ObjectType SPOSite -ObjectId $url -Detail "site '$title'" | Out-Null
            if ($admins.Count -gt 1) { Add-BtSpoSiteAdmin -Url $url -Admins $admins[1..($admins.Count - 1)] }
            Write-BtLog "[SPO-05] created $url; site collection admins: $($admins -join ', ')." 'OK'
        }
        catch {
            $failed += "$url : $(("$_" -split "`n")[0])"
            Write-BtLog "[SPO-05] $url failed: $_" 'ERROR'
        }
    }
    if ($failed.Count -gt 0) { throw "SPO-05: $($failed.Count) site(s) failed: $($failed -join '; ')" }
}
