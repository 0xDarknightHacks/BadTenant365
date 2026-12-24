<#
    Scenario EXO-08 - Mailbox Full Access grant onto a crown-jewel mailbox
    Workload   : Exchange Online    Write path : Exchange Online PowerShell
    Risk       : High
    Vulnerable state:
      An ordinary user holds FullAccess on the mailbox of a high-value user. (Scope narrowed on 2026-12-23 by operator
      decision from "tenant-wide" to one generated user -> one crown-jewel mailbox; no real or admin account is used.)
    Data source: the users produced by New-BadTenant365Company. The generator's IsCrownJewel flag is NOT stored anywhere
      (it is in memory only), so it is rebuilt exactly as the generator computes it: JobTitle -match
      'Chief|VP|Director|Finance|HR'. Generated users are recognised by their alias pattern first.last<number>.
    Selection (deterministic): TARGET = first crown-jewel mailbox by UPN; PRINCIPAL = first non-crown-jewel mailbox by UPN.
    Prerequisite: run New-BadTenant365Company -Provision -AssignLicense first (users need mailboxes). Without them this
      scenario logs a WARN and changes nothing.
    Ledger: MailboxPermission/Created, ObjectId = '<target>|<principal>'. Revert = Remove-MailboxPermission.
    AutoMapping is off, so the principal's Outlook is not changed.
#>
function Deploy-BtEXO08 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    # Live finding (2026-12-23): Get-User -RecipientTypeDetails UserMailbox returned nothing in this session although the
    # users have mailboxes, so list all users and filter afterwards.
    # Get-User exists in both the Exchange and Compliance sessions; an unqualified call hits the Compliance copy
    # (confirmed 2026-12-24), so call the Exchange copy explicitly.
    $mbx = @(& "$(Get-BtExoModuleName)\Get-User" -ResultSize Unlimited -ErrorAction Stop |
        Where-Object { "$($_.RecipientTypeDetails)" -eq 'UserMailbox' -and $_.UserPrincipalName -match '^[a-z]+\.[a-z]+\d+@' } | Sort-Object UserPrincipalName)
    $crown  = @($mbx | Where-Object { "$($_.Title)" -match 'Chief|VP|Director|Finance|HR' })
    $others = @($mbx | Where-Object { "$($_.Title)" -notmatch 'Chief|VP|Director|Finance|HR' })

    if ($crown.Count -eq 0 -or $others.Count -eq 0) {
        Write-BtLog "[EXO-08] Needs generated company mailboxes (found $($mbx.Count); crown-jewel $($crown.Count), others $($others.Count)). Run New-BadTenant365Company -Provision -AssignLicense first, wait for the mailboxes, then retry. Nothing changed." 'WARN'
        return
    }

    $target    = $crown[0].UserPrincipalName
    $principal = $others[0].UserPrincipalName

    $existing = @(Get-MailboxPermission -Identity $target -User $principal -ErrorAction SilentlyContinue |
        Where-Object { $_.AccessRights -contains 'FullAccess' -and -not $_.Deny })
    if ($existing.Count -gt 0) {
        Write-BtLog "[EXO-08] $principal already has FullAccess on $target - already in the vulnerable state." 'INFO'
        return
    }
    if ($Context.WhatIf) {
        Write-BtLog "[EXO-08] WhatIf: would grant FullAccess on crown-jewel mailbox $target ($($crown[0].Title)) to $principal (AutoMapping off)." 'INFO'
        return
    }

    Add-MailboxPermission -Identity $target -User $principal -AccessRights FullAccess -InheritanceType All -AutoMapping:$false -Confirm:$false -ErrorAction Stop | Out-Null
    Add-BtLedgerEntry -ScenarioId 'EXO-08' -Action Created -ObjectType MailboxPermission -ObjectId "$target|$principal" `
        -Detail "FullAccess on $target granted to $principal" | Out-Null
    Write-BtLog "[EXO-08] granted FullAccess on crown-jewel mailbox $target to $principal." 'OK'
}
