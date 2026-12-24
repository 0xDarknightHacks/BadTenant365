function Get-BtExoModuleName {
    <#
    .SYNOPSIS
        Returns the module name (path) of the Exchange Online session's cmdlet proxy module, so a
        cmdlet that exists in BOTH the Exchange Online and the Security & Compliance sessions can be
        called against Exchange explicitly: & "$(Get-BtExoModuleName)\Get-AdminAuditLogConfig".

    .DESCRIPTION
        Connect-ExchangeOnline and Connect-IPPSSession each import a proxy module, and a few cmdlets
        (for example Get-/Set-AdminAuditLogConfig) exist in both. An unqualified call resolves to
        whichever was imported last (the Security & Compliance copy), and live testing showed the two
        can report different values for UnifiedAuditLogIngestionEnabled. The Exchange Online copy is the
        one whose Set- actually changes the setting and whose Get- reflects it.
    #>
    [CmdletBinding()]
    param()
    $ci = @(Get-ConnectionInformation -ErrorAction Stop |
        Where-Object { $_.State -eq 'Connected' -and $_.ConnectionUri -notmatch 'compliance' -and $_.ModuleName } |
        Select-Object -First 1)
    if (-not $ci) { throw 'No connected Exchange Online session found (Connect-BadTenant365 -Workload Exchange).' }
    $ci[0].ModuleName
}
