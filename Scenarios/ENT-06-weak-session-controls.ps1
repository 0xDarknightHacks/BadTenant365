<#
    Scenario ENT-06 - Weak session controls
    Workload   : Entra ID
    Write path : Graph (Conditional Access policies)
    Risk       : Medium    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      Persistent browser sessions, no sign-in frequency, no token protection.
    Source checks: CIS.M365.5.2.2.4, CIS.M365.5.2.2.11, CIS.M365.5.2.2.13, CIS.M365.5.2.2.16, MT.1017, MT.1018, MT.1019

    Approach (weakness by removal): disable every ENABLED Conditional Access policy that applies a
    session control: sign-in frequency, 'never persistent' browser session, or token protection
    (secure sign-in session). Prior state ledgered; revert re-enables. No-op if none enabled.

    Assumption to verify live: Graph SDK property names SessionControls.SignInFrequency /
    PersistentBrowser / SecureSignInSession (IsEnabled, Mode).
    Graph permissions: Policy.Read.All + Policy.ReadWrite.ConditionalAccess.
#>
function Deploy-BtENT06 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $match = {
        $s = $_.SessionControls
        $freq   = $s -and $s.SignInFrequency -and ($s.SignInFrequency.IsEnabled -eq $true)
        $persist = $s -and $s.PersistentBrowser -and ($s.PersistentBrowser.IsEnabled -eq $true) -and ("$($s.PersistentBrowser.Mode)" -eq 'never')
        $token  = $s -and $s.SecureSignInSession -and ($s.SecureSignInSession.IsEnabled -eq $true)
        [bool]($freq -or $persist -or $token)
    }

    Disable-BtCaPolicies -Context $Context -ScenarioId 'ENT-06' -Match $match -Reason 'policy applying session controls'
}
