<#
    Scenario EXO-05 - Legacy and unauthenticated submission
    Workload   : Exchange Online
    Write path : Exchange Online PowerShell (Set-TransportConfig, Set-OrganizationConfig)
    Risk       : High    Status: Ready
    Vulnerable state:
      SMTP AUTH on, Direct Send accepted.
    Source checks: CIS.M365.6.5.1, 6.5.4, 6.5.5, CISA.MS.EXO.5.1, MT.1044, MT.1062

    Approach:
      1. TransportConfig.SmtpClientAuthenticationDisabled = false (SMTP AUTH enabled org-wide).
      2. OrganizationConfig.RejectDirectSend = false (Direct Send accepted) - only if the tenant exposes
         that property; otherwise skipped with an INFO line.
    Prior values ledgered (TransportConfig/Modified, OrganizationConfig/Modified).
    NOT DONE ON PURPOSE: turning "modern auth" off (OAuth2ClientProfileEnabled=false) would lock users out
    of Outlook sign-in in the lab, so it is left alone.
#>
function Deploy-BtEXO05 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $failed = @()

    try {
        $tc = Get-TransportConfig -ErrorAction Stop
        Invoke-BtSettingChange -Context $Context -ScenarioId 'EXO-05' -ObjectType TransportConfig -ObjectId 'Org' `
            -Current $tc -Desired @{ SmtpClientAuthenticationDisabled = $false } `
            -Write { param($c) Set-TransportConfig @c -ErrorAction Stop } `
            -Label 'transport config (SMTP AUTH)'
    }
    catch { $failed += "SMTP AUTH: $_"; Write-BtLog "[EXO-05] SMTP AUTH change failed: $_" 'ERROR' }

    try {
        $org = Get-OrganizationConfig -ErrorAction Stop
        if ($org.PSObject.Properties.Name -contains 'RejectDirectSend') {
            Invoke-BtSettingChange -Context $Context -ScenarioId 'EXO-05' -ObjectType OrganizationConfig -ObjectId 'Org' `
                -Current $org -Desired @{ RejectDirectSend = $false } `
                -Write { param($c) Set-OrganizationConfig @c -ErrorAction Stop } `
                -Label 'organization config (Direct Send)'
        }
        else {
            Write-BtLog '[EXO-05] Tenant does not expose OrganizationConfig.RejectDirectSend - Direct Send step skipped.' 'INFO'
        }
    }
    catch { $failed += "Direct Send: $_"; Write-BtLog "[EXO-05] Direct Send change failed: $_" 'ERROR' }

    if ($failed.Count -gt 0) { throw "EXO-05 partially failed: $($failed -join '; ')" }
}
