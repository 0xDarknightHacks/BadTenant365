function Invoke-BtDeleteWithRetry {
    # Deleting an object seconds after it was created can answer 404 / "null/invalid" (directory replica lag; seen live on E5
    # for a Conditional Access policy). Retry any error with a growing pause (3,6,9... s, 8 tries); a persistent error is raised.
    param([Parameter(Mandatory)] [scriptblock] $Script, [int] $MaxAttempts = 8)
    for ($try = 1; $try -le $MaxAttempts; $try++) {
        try { & $Script; return }
        catch { if ($try -eq $MaxAttempts) { throw }; Start-Sleep -Seconds (3 * $try) }
    }
}

function ConvertTo-BtHashtable {
    <#
    .SYNOPSIS
        Turns a ledger priorState (PSCustomObject after the JSON round-trip, or a
        hashtable) into a hashtable suitable for splatting / -BodyParameter.
    #>
    [CmdletBinding()]
    param($InputObject)
    if ($null -eq $InputObject) { return @{} }
    if ($InputObject -is [System.Collections.IDictionary]) { return @{} + $InputObject }
    $h = @{}
    foreach ($p in $InputObject.PSObject.Properties) { $h[$p.Name] = $p.Value }
    $h
}

function Remove-BtDeletedItem {
    # Permanently delete a soft-deleted directory object. Deletion can take a few seconds
    # to reach the recycle bin, so retry briefly.
    param([Parameter(Mandatory)] [string] $Id)
    for ($i = 1; $i -le 5; $i++) {
        try { Remove-MgDirectoryDeletedItem -DirectoryObjectId $Id -ErrorAction Stop; return }
        catch { if ($i -eq 5) { throw "deleted, but purge from recycle bin failed: $_" }; Start-Sleep -Seconds (2 * $i) }
    }
}

function Invoke-BtRevertEntry {
    <#
    .SYNOPSIS
        Reverses one ledger entry using the shared revert map.
    .DESCRIPTION
        Created  -> delete the object that was added.
        Modified -> write priorState back.
        Returns one status object: Reverted | Manual | Failed | Skipped | WhatIf.
        'Reverted' is reported ONLY when a write was actually performed; anything the
        engine cannot undo automatically is reported as 'Manual' with the documented
        undo from RevertMap.psd1, never as success. Honours -WhatIf.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        $Entry,

        # After deleting a Created user/group/app, also remove it from the Entra recycle
        # bin (permanent). Without this, deleted names stay reserved for 30 days and
        # re-provisioning the same company (same seed) fails on name conflicts.
        [switch] $PurgeDeleted
    )

    $map  = Get-BtRevertMap
    $type = $Entry.objectType
    $id   = $Entry.objectId
    $act  = $Entry.action

    function Out-Result([string] $Status, [string] $Detail = '') {
        [pscustomobject]@{ ScenarioId = $Entry.scenarioId; ObjectType = $type; ObjectId = $id; Action = $act; Status = $Status; Detail = $Detail }
    }

    if ($act -notin @('Created', 'Modified')) {
        return (Out-Result 'Skipped' "nothing to revert (action=$act)")
    }

    if (-not $map.ContainsKey($type)) {
        Write-BtLog "[$($Entry.scenarioId)] no revert-map entry for object type '$type' - revert manually." 'WARN'
        return (Out-Result 'Manual' 'no revert-map entry')
    }

    $prior = ConvertTo-BtHashtable $Entry.priorState
    if ($act -eq 'Modified' -and $prior.Count -eq 0) {
        Write-BtLog "[$($Entry.scenarioId)] $type '$id' was modified but no prior state was recorded - revert manually." 'WARN'
        return (Out-Result 'Manual' 'no priorState recorded')
    }

    $target = "$type '$id' ($act)"
    if (-not $PSCmdlet.ShouldProcess($target, 'Revert')) { return (Out-Result 'WhatIf') }

    # Each handler is keyed "<ObjectType>:<Action>". Only keys present here are automated.
    $handlers = @{
        'GraphResource:Modified'                   = { Invoke-BtGraphJson -Method PATCH -Uri $id -Body $prior | Out-Null }
        'AuthenticationMethodsPolicy:Modified'     = { Invoke-BtGraphJson -Method PATCH -Uri "/v1.0/policies/authenticationMethodsPolicy/authenticationMethodConfigurations/$id" -Body ($prior + @{ '@odata.type' = (Get-BtAuthMethodODataType $id) }) | Out-Null }
        'DeviceRegistrationPolicy:Modified'        = { Invoke-BtGraphJson -Method PUT -Uri $id -Body $prior | Out-Null }
        'ExternalInOutlook:Modified'               = { Set-ExternalInOutlook @prior -ErrorAction Stop }
        'TransportConfig:Modified'                 = { Set-TransportConfig @prior -ErrorAction Stop }
        'SharingPolicy:Modified'                   = { Set-SharingPolicy -Identity $id @prior -ErrorAction Stop }
        'OwaMailboxPolicy:Modified'                = { Set-OwaMailboxPolicy -Identity $id @prior -ErrorAction Stop }
        'HostedContentFilterPolicy:Modified'       = { Set-HostedContentFilterPolicy -Identity $id @prior -ErrorAction Stop }
        'HostedConnectionFilterPolicy:Modified'    = { Set-HostedConnectionFilterPolicy -Identity $id @prior -ErrorAction Stop }
        'MalwareFilterPolicy:Modified'             = { Set-MalwareFilterPolicy -Identity $id @prior -ErrorAction Stop }
        'AntiPhishPolicy:Modified'                 = { Set-AntiPhishPolicy -Identity $id @prior -ErrorAction Stop }
        'SafeLinksPolicy:Created'                  = { Remove-SafeLinksRule -Identity $id -Confirm:$false -ErrorAction SilentlyContinue; Remove-SafeLinksPolicy -Identity $id -Confirm:$false -ErrorAction Stop }
        'SafeAttachmentPolicy:Created'             = { Remove-SafeAttachmentRule -Identity $id -Confirm:$false -ErrorAction SilentlyContinue; Remove-SafeAttachmentPolicy -Identity $id -Confirm:$false -ErrorAction Stop }
        'AtpPolicyForO365:Modified'                = { Set-AtpPolicyForO365 -Identity $id @prior -ErrorAction Stop }
        'TeamsProtectionPolicy:Modified'           = { Set-TeamsProtectionPolicy -Identity $id @prior -ErrorAction Stop }
        'CsTeamsMessagingPolicy:Modified'          = { Set-CsTeamsMessagingPolicy -Identity $id @prior -ErrorAction Stop }
        'ReportSubmissionPolicy:Modified'          = { Set-ReportSubmissionPolicy -Identity $id @prior -ErrorAction Stop }
        'ProtectionAlert:Modified'                 = { Set-ProtectionAlert -Identity $id @prior -ErrorAction Stop }
        'DkimSigningConfig:Modified'               = { Set-DkimSigningConfig -Identity $id @prior -ErrorAction Stop }
        'DlpCompliancePolicy:Created'              = { Remove-DlpCompliancePolicy -Identity $id -Confirm:$false -ErrorAction Stop }
        'Label:Created'                            = { Remove-Label -Identity $id -Confirm:$false -ErrorAction Stop }
        'CsTeamsMeetingPolicy:Modified'            = { Set-CsTeamsMeetingPolicy -Identity $id @prior -ErrorAction Stop }
        'CsTeamsClientConfiguration:Modified'      = { Set-CsTeamsClientConfiguration -Identity $id @prior -ErrorAction Stop }
        'GraphResource:Created'                    = { Invoke-BtGraphJson -Method DELETE -Uri $id | Out-Null }
        # Live E5 run (2026-12-24): a CA policy deleted 8 s after it was created answered 404 (replica lag) -> retry.
        'ConditionalAccessPolicy:Created'          = { Invoke-BtDeleteWithRetry -Script { Remove-MgIdentityConditionalAccessPolicy -ConditionalAccessPolicyId $id -ErrorAction Stop } }
        'ConditionalAccessPolicy:Modified'         = { Update-MgIdentityConditionalAccessPolicy -ConditionalAccessPolicyId $id -BodyParameter $prior -ErrorAction Stop }
        'SecurityDefaultsPolicy:Modified'          = { Update-MgPolicyIdentitySecurityDefaultEnforcementPolicy -BodyParameter $prior -ErrorAction Stop }
        'EntraUser:Created'                        = { Invoke-BtDeleteWithRetry -Script { Remove-MgUser -UserId $id -ErrorAction Stop }; if ($PurgeDeleted) { Remove-BtDeletedItem $id } }
        'EntraUser:Modified'                       = { Update-MgUser  -UserId  $id -BodyParameter $prior -ErrorAction Stop }
        'EntraGroup:Created'                       = { Invoke-BtDeleteWithRetry -Script { Remove-MgGroup -GroupId $id -ErrorAction Stop }; if ($PurgeDeleted) { Remove-BtDeletedItem $id } }
        # Live run: the delete answered 404 for an app that reads still listed (replication lag) -> retry.
        'AppRegistration:Created'                  = { Invoke-BtGraphRetry -MaxAttempts 6 -Script { Remove-MgApplication -ApplicationId $id -ErrorAction Stop }; if ($PurgeDeleted) { Remove-BtDeletedItem $id } }
        'DirectoryObject:Created'                  = { Invoke-BtDeleteWithRetry -Script { Remove-MgDirectoryObject -DirectoryObjectId $id -ErrorAction Stop } }
        'RoleAssignment:Created'                   = { Invoke-BtDeleteWithRetry -Script { Remove-MgRoleManagementDirectoryRoleAssignment -UnifiedRoleAssignmentId $id -ErrorAction Stop } }
        'ActivityBasedTimeoutPolicy:Created'       = { Invoke-BtDeleteWithRetry -Script { Remove-MgPolicyActivityBasedTimeoutPolicy -ActivityBasedTimeoutPolicyId $id -ErrorAction Stop } }

        'RemoteDomain:Created'                     = { Remove-RemoteDomain  -Identity $id -Confirm:$false -ErrorAction Stop }
        'RemoteDomain:Modified'                    = { Set-RemoteDomain -Identity $id @prior -ErrorAction Stop }
        'HostedOutboundSpamFilterPolicy:Modified'  = { Set-HostedOutboundSpamFilterPolicy -Identity $id @prior -ErrorAction Stop }
        'TransportRule:Created'                    = { Remove-TransportRule -Identity $id -Confirm:$false -ErrorAction Stop }
        'OrganizationConfig:Modified'              = { Set-OrganizationConfig @prior -ErrorAction Stop }
        # Exchange Online copy explicitly: the cmdlet also exists in the Compliance session (see Get-BtExoModuleName).
        'AdminAuditLogConfig:Modified'             = { & "$(Get-BtExoModuleName)\Set-AdminAuditLogConfig" @prior -ErrorAction Stop }
        # ObjectId = "<target mailbox>|<principal>" (EXO-08)
        'MailboxPermission:Created'                = { $t, $s = $id -split '\|', 2; Remove-MailboxPermission -Identity $t -User $s -AccessRights FullAccess -InheritanceType All -Confirm:$false -ErrorAction Stop }
        # ObjectId = site URL (SPO-05); the site is lab-created, so deleting it also removes the admins that were added
        'SPOSite:Created'                          = { Remove-BtSpoSite -Url $id }

        # Live run: reading RequireAnonymousLinksExpireInDays can return a negative "not set" value, but a write only
        # accepts 0 (no expiry) or 1-730 -> the whole revert was rejected. Map any prior value below 1 to 0.
        'SPOTenantSetting:Modified'                = {
            $p = @{} + $prior
            if ($p.ContainsKey('RequireAnonymousLinksExpireInDays') -and $null -ne $p['RequireAnonymousLinksExpireInDays'] -and [int]$p['RequireAnonymousLinksExpireInDays'] -lt 1) {
                $p['RequireAnonymousLinksExpireInDays'] = 0
            }
            # Same for DefaultLinkPermission: an unset tenant reads 'None' but a write only accepts Edit or View.
            # View is the least-privileged equivalent of "not configured".
            foreach ($k in 'DefaultLinkPermission') {
                if ($p.ContainsKey($k) -and "$($p[$k])" -eq 'None') { $p[$k] = 'View' }
            }
            Set-BtSpoTenant -Settings $p
        }

        'CsTenantFederationConfiguration:Modified' = { Restore-BtTeamsFederation -Prior $prior }
    }

    $key = "${type}:${act}"
    if (-not $handlers.ContainsKey($key)) {
        $how = if ($act -eq 'Created') { $map[$type].CreatedUndo } else { $map[$type].ModifiedUndo }
        Write-BtLog "[$($Entry.scenarioId)] no automated handler for $target - revert manually: $how" 'WARN'
        return (Out-Result 'Manual' "$how")
    }

    try {
        & $handlers[$key]
        Write-BtLog "[$($Entry.scenarioId)] reverted $target." 'OK'
        Out-Result 'Reverted'
    }
    catch {
        Write-BtLog "[$($Entry.scenarioId)] revert FAILED for $target : $_" 'ERROR'
        Out-Result 'Failed' "$_"
    }
}
