<#
    Scenario ORG-02 - Public groups and enabled shared-mailbox sign-in
    Workload   : Entra ID (org-wide) / Exchange
    Write path : Graph (groups, users) + Exchange Online PowerShell (Get-Mailbox, read-only)
    Risk       : Medium    Status: Ready
    Vulnerable state:
      Unapproved public Microsoft 365 groups; shared mailbox accounts allowed to sign in.
    Source checks: CIS.M365.1.2.1, 1.2.2

    1. Creates the Microsoft 365 group 'BT365-public-group' with visibility Public (anyone can join/read it).
       Ledger EntraGroup/Created (revert deletes it). Skipped if it exists. Existing groups are NOT made public.
    2. For every shared mailbox whose user account is disabled (the Microsoft default), sets accountEnabled = true.
       Ledger GraphResource/Modified per account (ObjectId = /v1.0/users/<id>); revert disables it again.
       The accounts have no known password, so this widens the attack surface without handing out access.
    Each part is independent; failures are summarised at the end.
#>
function Deploy-BtORG02 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $failed = @()

    try {
        $name = 'BT365-public-group'
        $ex = Invoke-BtGraphJson -Method GET -Uri ("/v1.0/groups?`$filter=displayName eq '$name'&`$select=id")
        if (@($ex.value).Count -gt 0) {
            Write-BtLog "[ORG-02] Group '$name' already exists - skipped." 'INFO'
        }
        elseif ($Context.WhatIf) {
            Write-BtLog "[ORG-02] WhatIf: would create public Microsoft 365 group '$name'." 'INFO'
        }
        else {
            $g = Invoke-BtGraphJson -Method POST -Uri '/v1.0/groups' -Body @{
                displayName     = $name
                description     = 'BadTenant365 lab: unapproved public group'
                mailNickname    = 'bt365publicgroup'
                mailEnabled     = $true
                securityEnabled = $false
                groupTypes      = @('Unified')
                visibility      = 'Public'
            }
            Add-BtLedgerEntry -ScenarioId 'ORG-02' -Action Created -ObjectType EntraGroup -ObjectId $g.id `
                -Detail "public Microsoft 365 group '$name'" | Out-Null
            Write-BtLog "[ORG-02] Created public group '$name'." 'OK'
        }
    }
    catch { $failed += "public group: $_"; Write-BtLog "[ORG-02] public group failed: $_" 'ERROR' }

    try {
        $shared = @(Get-Mailbox -RecipientTypeDetails SharedMailbox -ResultSize Unlimited -ErrorAction Stop)
        if ($shared.Count -eq 0) { Write-BtLog '[ORG-02] No shared mailboxes exist - sign-in part skipped.' 'INFO' }
        foreach ($sm in $shared) {
            $oid = "$($sm.ExternalDirectoryObjectId)"
            if (-not $oid) { Write-BtLog "[ORG-02] Shared mailbox '$($sm.PrimarySmtpAddress)' has no directory id - skipped." 'INFO'; continue }
            try {
                Set-BtGraphSetting -Context $Context -ScenarioId 'ORG-02' -Uri "/v1.0/users/$oid" `
                    -Desired @{ accountEnabled = $true } -Label "shared mailbox account $($sm.PrimarySmtpAddress)"
            }
            catch { $failed += "$($sm.PrimarySmtpAddress): $_"; Write-BtLog "[ORG-02] $($sm.PrimarySmtpAddress) failed: $_" 'ERROR' }
        }
    }
    catch { $failed += "shared mailboxes: $_"; Write-BtLog "[ORG-02] shared mailbox step failed: $_" 'ERROR' }

    if ($failed.Count -gt 0) { throw "ORG-02 partially failed: $($failed -join '; ')" }
}
