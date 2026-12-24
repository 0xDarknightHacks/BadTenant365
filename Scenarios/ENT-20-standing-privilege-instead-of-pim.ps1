<#
    Scenario ENT-20 - Standing privilege instead of PIM
    Workload   : Entra ID
    Write path : Graph (v1.0 role management policy rules)
    Risk       : High
    Licensing  : Entra ID P2 (present: AAD_PREMIUM_P2 x1 in the lab tenant)
    Vulnerable state:
      For Global Administrator and Privileged Role Administrator the PIM policy rules are weakened:
        - Approval_EndUser_Assignment      : activation needs no approval
        - Notification_Admin_EndUser_Assignment : no admin alert when the role is activated
        - Notification_Admin_Admin_Assignment   : no admin alert when the role is assigned
        - Expiration_Admin_Assignment      : permanent active assignments allowed
        - Expiration_Admin_Eligibility     : permanent eligibility allowed
    Source checks: CIS.M365.5.3.1, 5.3.4, 5.3.5, CISA.MS.AAD.7.4-7.9, ASD.ISM-1649, MT.1030, MT.1031, DISA.V-270335, V-270255

    How it works (Microsoft Learn: unifiedRoleManagementPolicyRule update):
      PATCH /policies/roleManagementPolicies/{policyId}/rules/{ruleId}. The body must carry @odata.type, id and target;
      only changed properties are needed. The app permission RoleManagement.ReadWrite.Directory (already required by the
      tool) is accepted by this API.
    Revert: every changed rule is ledgered GraphResource/Modified with ObjectId = the rule URI and the prior values of the
      properties that were changed (the whole `setting` object for the approval rule), so revert is a PATCH back.
    Notes:
      - A rule that already has the weak value is left alone (no ledger entry).
      - The permanent-assignment rules also depend on the tenant's role policy defaults; if the live value is already weak
        the scenario logs "already in the vulnerable state".
      - ENT-19 creates permanent Global Administrator assignments; this scenario weakens the policy around them.
    Assumptions to verify live: the service accepts notificationLevel 'Critical' with default recipients off and an
      empty recipient list; the approval rule accepts a full `setting` object with isApprovalRequired=false.
#>
function Deploy-BtENT20 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    $roles = [ordered]@{
        'Global Administrator'          = '62e90394-69f5-4237-9190-012177145e10'
        'Privileged Role Administrator' = 'e8611ab8-c189-46e8-94e1-60213ab1f814'
    }

    # Per rule: Check = what "already weak" looks like; Patch = properties to write; Carry = properties copied into
    # the body and the prior state unchanged (the API wants them with the rule type); PriorKeys = extra properties to
    # remember for the revert.
    $specs = @(
        @{ Id = 'Approval_EndUser_Assignment'
           Why = 'no approval to activate'
           Check = @{ setting = @{ isApprovalRequired = $false } }
           Patch = { param($cur) $s = ConvertTo-BtPlainValue $cur['setting']; if ($null -eq $s) { $s = @{} }; $s['isApprovalRequired'] = $false; @{ setting = $s } }
           Carry = @(); PriorKeys = @('setting') },
        @{ Id = 'Notification_Admin_EndUser_Assignment'
           Why = 'no admin alert on activation'
           Check = @{ isDefaultRecipientsEnabled = $false; notificationRecipients = @(); notificationLevel = 'Critical' }
           Patch = { param($cur) @{ isDefaultRecipientsEnabled = $false; notificationRecipients = @(); notificationLevel = 'Critical' } }
           Carry = @('notificationType', 'recipientType'); PriorKeys = @('isDefaultRecipientsEnabled', 'notificationRecipients', 'notificationLevel') },
        @{ Id = 'Notification_Admin_Admin_Assignment'
           Why = 'no admin alert on assignment'
           Check = @{ isDefaultRecipientsEnabled = $false; notificationRecipients = @(); notificationLevel = 'Critical' }
           Patch = { param($cur) @{ isDefaultRecipientsEnabled = $false; notificationRecipients = @(); notificationLevel = 'Critical' } }
           Carry = @('notificationType', 'recipientType'); PriorKeys = @('isDefaultRecipientsEnabled', 'notificationRecipients', 'notificationLevel') },
        @{ Id = 'Expiration_Admin_Assignment'
           Why = 'permanent active assignment allowed'
           Check = @{ isExpirationRequired = $false }
           Patch = { param($cur) @{ isExpirationRequired = $false } }
           Carry = @(); PriorKeys = @('isExpirationRequired', 'maximumDuration') },
        @{ Id = 'Expiration_Admin_Eligibility'
           Why = 'permanent eligibility allowed'
           Check = @{ isExpirationRequired = $false }
           Patch = { param($cur) @{ isExpirationRequired = $false } }
           Carry = @(); PriorKeys = @('isExpirationRequired', 'maximumDuration') }
    )

    $assignments = Invoke-BtGraphJson -Method GET -Uri "/v1.0/policies/roleManagementPolicyAssignments?`$filter=scopeId eq '/' and scopeType eq 'DirectoryRole'&`$expand=policy(`$expand=rules)"
    $failed = @(); $changed = 0

    foreach ($roleName in $roles.Keys) {
        $roleId = $roles[$roleName]
        $a = @($assignments.value | Where-Object { $_['roleDefinitionId'] -eq $roleId }) | Select-Object -First 1
        if (-not $a -or -not $a['policy']) {
            Write-BtLog "[ENT-20] No PIM role policy found for $roleName - skipped." 'WARN'
            continue
        }
        $policyId = $a['policyId']
        if (-not $policyId) { $policyId = $a['policy']['id'] }
        $rules = @($a['policy']['rules'])

        foreach ($spec in $specs) {
            $cur = $rules | Where-Object { $_['id'] -eq $spec.Id } | Select-Object -First 1
            if (-not $cur) { Write-BtLog "[ENT-20] $roleName has no rule '$($spec.Id)' - skipped." 'INFO'; continue }

            $label = "$roleName / $($spec.Id) ($($spec.Why))"
            if (Test-BtSameValue $cur $spec.Check) {
                Write-BtLog "[ENT-20] $label already in the vulnerable state - nothing to change." 'INFO'
                continue
            }

            $patch = & $spec.Patch $cur
            if ($Context.WhatIf) {
                Write-BtLog "[ENT-20] WhatIf: would weaken PIM rule $label : $((ConvertTo-Json -InputObject $patch -Compress -Depth 6))" 'INFO'
                continue
            }

            try {
                $base  = @{ '@odata.type' = $cur['@odata.type']; id = $cur['id']; target = (ConvertTo-BtPlainValue $cur['target']) }
                $prior = @{} + $base
                foreach ($k in ($spec.Carry + $spec.PriorKeys | Select-Object -Unique)) {
                    if ($cur.ContainsKey($k)) { $prior[$k] = ConvertTo-BtPlainValue $cur[$k] }
                }
                $body = @{} + $base
                foreach ($k in $spec.Carry) { if ($cur.ContainsKey($k)) { $body[$k] = ConvertTo-BtPlainValue $cur[$k] } }
                foreach ($k in $patch.Keys) { $body[$k] = $patch[$k] }

                $uri = "/v1.0/policies/roleManagementPolicies/$policyId/rules/$($spec.Id)"
                Invoke-BtGraphJson -Method PATCH -Uri $uri -Body $body | Out-Null
                Add-BtLedgerEntry -ScenarioId 'ENT-20' -Action Modified -ObjectType GraphResource -ObjectId $uri `
                    -PriorState $prior -Detail "PIM rule weakened: $label" | Out-Null
                Write-BtLog "[ENT-20] weakened PIM rule $label." 'OK'
                $changed++
            }
            catch {
                $failed += "$label : $(("$_" -split "`n")[0])"
                Write-BtLog "[ENT-20] could not change $label : $_" 'ERROR'
            }
        }
    }

    if ($failed.Count -gt 0) { throw "ENT-20: $($failed.Count) PIM rule change(s) failed: $($failed -join '; ')" }
}
