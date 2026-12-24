<#
    Scenario MDO-10 - Teams ZAP and user reporting off
    Workload   : Defender for Office 365 / Teams
    Write path : Exchange Online PowerShell + Teams
    Risk       : Medium    Status: Verify write path
    Vulnerable state:
      No zero-hour auto purge for Teams messages; no security reporting in Teams.
    Source checks: CIS.M365.2.4.4, CIS.M365.8.6.1

    Three independent steps (each is a no-op when already set; unexposed properties are skipped):
      1. Set-TeamsProtectionPolicy: ZapEnabled = false.                      -> TeamsProtectionPolicy/Modified
      2. Set-CsTeamsMessagingPolicy -Identity Global: AllowSecurityEndUserReporting = false. -> CsTeamsMessagingPolicy/Modified
      3. Set-ReportSubmissionPolicy: ReportChatMessageEnabled and ReportChatMessageToCustomizedAddressEnabled = false.
                                                                              -> ReportSubmissionPolicy/Modified
    New revert types: TeamsProtectionPolicy, CsTeamsMessagingPolicy; handler added for ReportSubmissionPolicy.
    Assumptions to verify live: cmdlet/parameter names above; Set-ReportSubmissionPolicy accepting -Identity
    (ObjectId = the policy's Identity as read). If a revert fails it is reported Failed, never success.
#>
function Deploy-BtMDO10 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $failed = @()

    try {
        $tp = @(Get-TeamsProtectionPolicy -ErrorAction Stop) | Select-Object -First 1
        if ($tp) {
            $want = Get-BtPresentProps -Current $tp -ScenarioId 'MDO-10' -Label 'Teams protection policy' -Want @{ ZapEnabled = $false }
            if ($want.Count -gt 0) {
                # Live run: Set-TeamsProtectionPolicy rejected the Identity read from Get ("tenant\Default Teams
                # Protection Policy" not found). The documented identity is 'Teams Protection Policy'; try it first,
                # then what Get returned. The ledger ObjectId is the identity that worked (revert reuses it).
                $cands = @('Teams Protection Policy', "$($tp.Identity)", "$($tp.Name)") | Where-Object { $_ } | Select-Object -Unique
                $done = $false; $errs = @()
                foreach ($cand in $cands) {
                    $tid = $cand
                    try {
                        Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-10' -ObjectType TeamsProtectionPolicy -ObjectId $tid `
                            -Current $tp -Desired $want `
                            -Write { param($c) Set-TeamsProtectionPolicy -Identity $tid @c -ErrorAction Stop } `
                            -Label 'Teams protection policy (ZAP)'
                        $done = $true; break
                    }
                    catch { $errs += "[$cand] $_" }
                }
                # Live run: Get-TeamsProtectionPolicy works, but Set-TeamsProtectionPolicy answers "object couldn't be
                # found" for every identity (also with -WhatIf), so this app-only connection cannot write it. Warn and
                # continue: the other two steps are verified live. Set ZAP for Teams manually in the Defender portal.
                if (-not $done) {
                    Write-BtLog "[MDO-10] Teams ZAP could not be changed with this connection (Set-TeamsProtectionPolicy cannot find the policy); set it in the Defender portal. Tried: $($errs.Count) identities." 'WARN'
                }
            }
        }
        else { Write-BtLog '[MDO-10] No Teams protection policy found - ZAP step skipped.' 'INFO' }
    }
    catch { $failed += "Teams ZAP: $_"; Write-BtLog "[MDO-10] Teams ZAP step failed: $_" 'ERROR' }

    try {
        $mid = 'Global'
        $mp  = Get-CsTeamsMessagingPolicy -Identity $mid -ErrorAction Stop
        $want = Get-BtPresentProps -Current $mp -ScenarioId 'MDO-10' -Label 'Teams messaging policy' -Want @{ AllowSecurityEndUserReporting = $false }
        if ($want.Count -gt 0) {
            Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-10' -ObjectType CsTeamsMessagingPolicy -ObjectId $mid `
                -Current $mp -Desired $want `
                -Write { param($c) Set-CsTeamsMessagingPolicy -Identity $mid @c -ErrorAction Stop } `
                -Label 'Teams messaging policy (security reporting)'
        }
    }
    catch { $failed += "Teams reporting: $_"; Write-BtLog "[MDO-10] Teams security-reporting step failed: $_" 'ERROR' }

    try {
        $rp = @(Get-ReportSubmissionPolicy -ErrorAction Stop) | Select-Object -First 1
        if ($rp) {
            $want = Get-BtPresentProps -Current $rp -ScenarioId 'MDO-10' -Label 'report submission policy' -Want @{
                ReportChatMessageEnabled                    = $false
                ReportChatMessageToCustomizedAddressEnabled = $false
            }
            $rid = "$($rp.Identity)"; if (-not $rid) { $rid = 'DefaultReportSubmissionPolicy' }
            if ($want.Count -gt 0) {
                Invoke-BtSettingChange -Context $Context -ScenarioId 'MDO-10' -ObjectType ReportSubmissionPolicy -ObjectId $rid `
                    -Current $rp -Desired $want `
                    -Write { param($c) Set-ReportSubmissionPolicy -Identity $rid @c -ErrorAction Stop } `
                    -Label 'report submission policy (chat reporting)'
            }
        }
        else { Write-BtLog '[MDO-10] No report submission policy found - skipped.' 'INFO' }
    }
    catch { $failed += "report submission: $_"; Write-BtLog "[MDO-10] report submission step failed: $_" 'ERROR' }

    if ($failed.Count -gt 0) { throw "MDO-10 partially failed: $($failed -join '; ')" }
}
