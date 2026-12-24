<#
    Scenario MDO-12 - DKIM disabled
    Workload   : Exchange Online / Defender for Office 365
    Write path : Exchange Online PowerShell (Set-DkimSigningConfig)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      DKIM signing off for accepted domains.
    Source checks: CIS.M365.2.1.9, CISA.MS.EXO.3.1, ORCA.108

    For every DKIM signing config that is currently Enabled, sets Enabled = false. Each domain is its own
    ledger entry (DkimSigningConfig/Modified, ObjectId = domain, NEW revert type); revert re-enables it.
    A failure on one domain is collected and reported at the end; others still run.
#>
function Deploy-BtMDO12 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $configs = @(Get-DkimSigningConfig -ErrorAction Stop)
    if ($configs.Count -eq 0) {
        $doms = @(Get-AcceptedDomain -ErrorAction SilentlyContinue | ForEach-Object { "$($_.DomainName)" })
        Write-BtLog "[MDO-12] No DKIM signing config exists for the accepted domain(s) ($($doms -join ', ')) - no custom DKIM signing is enabled, so the tenant is already in the vulnerable state." 'INFO'
        return
    }

    $failed = @()
    foreach ($c in $configs) {
        $id = "$($c.Domain)"
        try {
            Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-12' -ObjectType DkimSigningConfig -ObjectId $id `
                -Current $c -Desired @{ Enabled = $false } `
                -Write { param($w) Set-DkimSigningConfig -Identity $id @w -ErrorAction Stop } `
                -Label "DKIM signing for '$id'"
        }
        catch { $failed += "${id}: $_"; Write-BtLog "[MDO-12] DKIM change for '$id' failed: $_" 'ERROR' }
    }
    if ($failed.Count -gt 0) { throw "MDO-12 partially failed: $($failed -join '; ')" }
}
