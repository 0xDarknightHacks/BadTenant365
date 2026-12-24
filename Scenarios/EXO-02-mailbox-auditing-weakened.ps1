<#
    Scenario EXO-02 - Mailbox auditing weakened
    Workload   : Exchange Online
    Write path : Exchange Online PowerShell (Set-OrganizationConfig -AuditDisabled)
    Risk       : Medium (lowers visibility)    Status: Ready
    Vulnerable state:
      Organization-wide mailbox auditing is turned off.
    Source checks: CIS.M365.6.1.1, 6.1.2, 6.1.3, CISA.MS.EXO.13.1

    Sets OrganizationConfig.AuditDisabled = true (mailbox audit logging off tenant-wide). Prior value is
    ledgered as OrganizationConfig/Modified; revert restores it. No-op if already disabled.
    PARTIAL: per-mailbox audit bypass and trimmed audited actions are NOT changed (they would touch
    specific user mailboxes).
    Side effect: mailbox audit events stop being recorded while this is on.
#>
function Deploy-BtEXO02 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $cur = Get-OrganizationConfig -ErrorAction Stop
    Invoke-BtSettingChange -Context $Context -ScenarioId 'EXO-02' -ObjectType OrganizationConfig -ObjectId 'Org' `
        -Current $cur -Desired @{ AuditDisabled = $true } `
        -Write { param($c) Set-OrganizationConfig @c -ErrorAction Stop } `
        -Label 'organization config (mailbox auditing)'
}
