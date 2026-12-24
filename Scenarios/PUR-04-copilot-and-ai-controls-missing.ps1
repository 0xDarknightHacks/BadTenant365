<#
    Scenario PUR-04 - Copilot and AI controls missing
    Workload   : Purview
    Write path : Security & Compliance PowerShell
    Risk       : Medium    Status: Assertion only
    Licensing  : Business Premium=Verify licence; E5=Verify licence
    Op note    : none
    Vulnerable state:
      No DLP, retention or risk policy for AI locations
    Source checks: CIS.M365.3.2.3, MT.1174, MT.1175, MT.1176

    ASSERTION ONLY, like PUR-05: "no enforcing control for AI locations" is the tenant default, so nothing is
    written. The check reads the DLP and retention policies and reports whether any policy covers the Copilot
    location ('Copilot.M365' appears in the policy's Locations JSON, live-confirmed) and whether it is enforcing
    (DLP Mode = Enable; retention Enabled). Policies are never removed by this tool.
    Live check (CDX tenant): one Copilot DLP policy in TestWithNotifications mode, no retention policy
    -> not enforcing -> already vulnerable.
#>
function Deploy-BtPUR04 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $dlpAi = @(Get-DlpCompliancePolicy -ErrorAction Stop | Where-Object { "$($_.Locations)" -match 'Copilot' })
    $dlpOn = @($dlpAi | Where-Object { "$($_.Mode)" -eq 'Enable' })

    $retOn = @()
    try {
        $retOn = @(Get-RetentionCompliancePolicy -ErrorAction Stop |
            Where-Object { ("$($_.Locations)" -match 'Copilot') -and ($_.Enabled -eq $true) })
    }
    catch { Write-BtLog "[PUR-04] Could not read retention policies: $_" 'WARN' }

    foreach ($p in $dlpAi) { Write-BtLog "[PUR-04] AI-location DLP policy '$($p.Name)' mode=$($p.Mode)." 'INFO' }

    if ($dlpOn.Count -eq 0 -and $retOn.Count -eq 0) {
        Write-BtLog '[PUR-04] No enforcing DLP or retention policy covers the Copilot/AI location - already vulnerable, nothing to change.' 'INFO'
    }
    else {
        Write-BtLog "[PUR-04] An enforcing AI-location policy exists ($(@($dlpOn + $retOn | ForEach-Object { $_.Name }) -join ', ')) - the tenant is NOT in the vulnerable state; this tool does not remove policies." 'WARN'
    }
}
