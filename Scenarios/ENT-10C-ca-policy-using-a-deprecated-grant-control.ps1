<#
    Scenario ENT-10C - Conditional Access policy using a deprecated grant control   (split from ENT-10)   [BLOCKED]
    Workload   : Entra ID    Write path : Graph (v1.0 identity/conditionalAccess/policies)
    Intended vulnerable state: a policy that requires the deprecated 'approvedApplication' (Require approved client app) control.
    Why it is blocked (live, 2026-12-23, twice): the service refuses to CREATE such a policy in any state. Report-only and
      disabled both returned HTTP 400: "1341: The 'Require Approved App' grant control is retired and policies using it can
      only be disabled or deleted." Existing policies could be disabled; new ones cannot be made. No other deprecated grant
      control was identified, so there is no write path. The stub throws NotImplementedException so a run records
      NotImplemented instead of Failed.
    To unblock: name another deprecated or retired Conditional Access construct that the API still accepts.
#>
function Deploy-BtENT10C {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Write-BtLog "[ENT-10C] The retired 'Require approved client app' control can no longer be used in a new policy (service refuses, live-tested) - blocked." 'WARN'
    throw [System.NotImplementedException]::new('ENT-10C: the service rejects new policies using the retired approvedApplication control, even disabled (live-tested).')
}
