<#
    Scenario MDO-11 - Alert policies disabled
    Workload   : Defender for Office 365 / Purview alerting
    Write path : Security & Compliance PowerShell (Set-ProtectionAlert -Disabled)
    Risk       : Medium (lowers visibility)    Status: Blocked (no write path)
    Vulnerable state:
      Protection alerts off or sent nowhere.
    Source checks: CISA.MS.SECURITYSUITE.4.1, 4.2, ORCA.242

    BLOCKED after live testing: 46 of the 47 alert policies in the tenant are system rules
    (Get-ProtectionAlert ... IsSystemRule = True). Get-ProtectionAlert lists them, but Set-ProtectionAlert answers
    "There is no rule matching identity" for the identity path, the GUID and the name, even with -WhatIf.
    System alerts cannot be modified through this cmdlet. See _implementation/02_blocked/MDO-11.md.
#>
function Deploy-BtMDO11 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    throw [System.NotImplementedException]::new('MDO-11: system alert policies cannot be disabled with Set-ProtectionAlert (live-tested).')
}
