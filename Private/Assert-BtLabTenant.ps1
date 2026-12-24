function Assert-BtLabTenant {
    <#
    .SYNOPSIS
        Safety gate run before anything that writes to the tenant (deploy, company
        provisioning, revert). Throws unless the connected tenant is an explicitly
        allow-listed lab tenant.

    .DESCRIPTION
        Checks, in order:
          1. config 'labTenantIds' exists and contains the configured tenantId.
             (Opt-in by design: nothing runs until you write the lab tenant's ID there.)
          2. When Graph is connected, the tenant Graph is actually signed in to matches.
          3. When Graph is connected, the tenant has no verified custom (non-
             *.onmicrosoft.com) domains. CDX demo tenants have none; production tenants
             almost always do. Override only with config 'allowCustomDomains': true.
        Returns a short description of the tenant for confirmation prompts.
    #>
    [CmdletBinding()]
    param()

    $cfg = $script:BtConfig
    if (-not $cfg) { throw 'Not connected. Run Connect-BadTenant365 first.' }

    $allowed = @($cfg.labTenantIds | Where-Object { $_ })
    if (-not $allowed) {
        throw "Safety gate: config has no 'labTenantIds'. Add the lab tenant's ID (`"labTenantIds`": [`"$($cfg.tenantId)`"]) to confirm it is a disposable lab/CDX tenant."
    }
    if ($cfg.tenantId -notin $allowed) {
        throw "Safety gate: tenant $($cfg.tenantId) is not in config 'labTenantIds'. Refusing to write."
    }

    $desc = "tenant $($cfg.tenantId)"
    if ($script:BtConnections -and $script:BtConnections['Graph']) {
        $ctx = Get-MgContext
        if ($ctx -and $ctx.TenantId -and $ctx.TenantId -ne $cfg.tenantId) {
            throw "Safety gate: Graph is signed in to tenant $($ctx.TenantId), but config says $($cfg.tenantId)."
        }

        try {
            Import-Module Microsoft.Graph.Identity.DirectoryManagement -ErrorAction Stop
            $org = Get-MgOrganization -ErrorAction Stop | Select-Object -First 1
        }
        catch {
            throw "Safety gate: could not read the tenant's organization details to verify it is a lab tenant (grant Organization.Read.All). $_"
        }
        $custom = @($org.VerifiedDomains | Where-Object { $_.Name -notmatch '\.onmicrosoft\.com$' } | ForEach-Object Name)
        if ($custom -and -not $cfg.allowCustomDomains) {
            throw "Safety gate: tenant '$($org.DisplayName)' has verified custom domain(s): $($custom -join ', '). That looks like a real tenant. Set 'allowCustomDomains': true in config only if you are certain it is a lab."
        }
        $initial = ($org.VerifiedDomains | Where-Object { $_.IsInitial } | Select-Object -First 1).Name
        $desc = "'$($org.DisplayName)' ($initial, $($cfg.tenantId))"
    }
    else {
        Write-BtLog 'Safety gate: Graph not connected, so custom-domain check skipped (allow-list check passed).' 'WARN'
    }
    $desc
}
