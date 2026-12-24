<#
    Scenario MDO-08 - Safe Documents off or bypassable
    Workload   : Defender for Office 365 (E5 / Defender for Endpoint licensed users)
    Write path : Exchange Online PowerShell (Set-AtpPolicyForO365)
    Risk       : Medium    Status: Ready    Licensing: Business Premium=No, E5=Yes
    Vulnerable state:
      Safe Documents disabled, or click-through to open unverified documents allowed.
    Source checks: ORCA.225, ORCA.234

    Global ATP policy: EnableSafeDocs = false, AllowSafeDocsOpen = true. Properties the tenant does not expose
    (no licence) are skipped, in which case the scenario is a logged no-op. Prior ledgered as
    AtpPolicyForO365/Modified (type shared with MDO-07).
#>
function Deploy-BtMDO08 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $atp = @(Get-AtpPolicyForO365 -ErrorAction Stop) | Select-Object -First 1
    $want = Get-BtPresentProps -Current $atp -ScenarioId 'MDO-08' -Label 'ATP policy for O365' -Want @{
        EnableSafeDocs    = $false
        AllowSafeDocsOpen = $true
    }
    if ($want.Count -eq 0) { Write-BtLog '[MDO-08] Safe Documents settings not exposed (licence?) - nothing to change.' 'INFO'; return }

    $aid = "$($atp.Identity)"; if (-not $aid) { $aid = 'Default' }
    Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-08' -ObjectType AtpPolicyForO365 -ObjectId $aid `
        -Current $atp -Desired $want `
        -Write { param($c) Set-AtpPolicyForO365 -Identity $aid @c -ErrorAction Stop } `
        -Label 'Safe Documents settings'
}
