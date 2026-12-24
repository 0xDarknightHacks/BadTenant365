# Thin wrappers so scenarios work with either SharePoint flavour:
#   SPO : Microsoft.Online.SharePoint.PowerShell (Windows only)  -> Get-/Set-SPOTenant
#   PnP : PnP.PowerShell (Windows, Linux, macOS)                 -> Get-/Set-PnPTenant
# Connect-BadTenant365 records which one is live in $script:BtSharePointFlavor.
# Both cmdlet families share the same tenant property / parameter names.

function Get-BtSpoTenant {
    # The read takes about a minute on a live tenant, so a result is reused for 5 minutes; any write clears it.
    [CmdletBinding()] param()
    if ($script:BtSpoTenantCache -and $script:BtSpoTenantCacheTime -and ((Get-Date) - $script:BtSpoTenantCacheTime).TotalSeconds -lt 300) {
        return $script:BtSpoTenantCache
    }
    $t = if ($script:BtSharePointFlavor -eq 'PnP') { Get-PnPTenant -ErrorAction Stop }
         else                                      { Get-SPOTenant -ErrorAction Stop }
    $script:BtSpoTenantCache     = $t
    $script:BtSpoTenantCacheTime = Get-Date
    $t
}

function Set-BtSpoTenant {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable] $Settings)
    $script:BtSpoTenantCache = $null
    if ($script:BtSharePointFlavor -eq 'PnP') { Set-PnPTenant  @Settings -ErrorAction Stop }
    else                                      { Set-SPOTenant @Settings -ErrorAction Stop }
    $script:BtSpoTenantCache = $null
}

# ---- Site-level wrappers (SPO-05). The PnP path is the one used on Linux; the SPO path is the documented equivalent
# and has not been exercised. ----
function Get-BtSpoSite {
    [CmdletBinding()] param([Parameter(Mandatory)] [string] $Url)
    try {
        if ($script:BtSharePointFlavor -eq 'PnP') { Get-PnPTenantSite -Identity $Url -ErrorAction Stop }
        else                                      { Get-SPOSite -Identity $Url -ErrorAction Stop }
    }
    catch { $null }
}

function New-BtSpoSite {
    [CmdletBinding()] param([Parameter(Mandatory)] [string] $Url, [Parameter(Mandatory)] [string] $Title, [Parameter(Mandatory)] [string] $Owner)
    if ($script:BtSharePointFlavor -eq 'PnP') { New-PnPTenantSite -Title $Title -Url $Url -Owner $Owner -TimeZone 4 -Template 'STS#3' -Wait -ErrorAction Stop | Out-Null }
    else                                      { New-SPOSite -Url $Url -Owner $Owner -StorageQuota 1000 -Title $Title -Template 'STS#3' -ErrorAction Stop | Out-Null }
}

function Add-BtSpoSiteAdmin {
    [CmdletBinding()] param([Parameter(Mandatory)] [string] $Url, [Parameter(Mandatory)] [string[]] $Admins)
    if ($script:BtSharePointFlavor -eq 'PnP') { Set-PnPTenantSite -Identity $Url -Owners $Admins -ErrorAction Stop }
    else { foreach ($a in $Admins) { Set-SPOUser -Site $Url -LoginName $a -IsSiteCollectionAdmin $true -ErrorAction Stop | Out-Null } }
}

function Remove-BtSpoSite {
    # Deletes the site and skips the recycle bin (the sites are lab objects created by this tool).
    [CmdletBinding()] param([Parameter(Mandatory)] [string] $Url)
    if ($script:BtSharePointFlavor -eq 'PnP') { Remove-PnPTenantSite -Url $Url -Force -SkipRecycleBin -ErrorAction Stop }
    else {
        Remove-SPOSite -Identity $Url -Confirm:$false -ErrorAction Stop
        Remove-SPODeletedSite -Identity $Url -Confirm:$false -ErrorAction SilentlyContinue
    }
}
