function Remove-BadTenant365Deployment {
    <#
    .SYNOPSIS
        Reverses a deployment or company run, undoing only what that run added, using
        the run ledger and the shared revert map.

    .DESCRIPTION
        Reads the ledger for a run (by -RunId, -LedgerPath, or -Latest), then replays
        entries in reverse order through Invoke-BtRevertEntry:
          Created  -> delete the added object
          Modified -> restore the recorded priorState
        Safety:
          - the lab-tenant safety gate must pass;
          - the ledger's tenantId must match the connected tenant;
          - preview (-WhatIf) runs and already-reverted runs are refused (use -Force to
            replay an already-reverted run).
        On completion the ledger is stamped as reverted with a per-entry result.
        Returns the per-entry results (Reverted / Manual / Failed / Skipped).

    .PARAMETER Latest
        Revert the most recent run that made real changes and has not been reverted.
        Company and deployment runs are separate runs; call again to revert the next one.
        A run that changed nothing leaves no ledger entries and is skipped, so -Latest can land on an
        OLDER run (often the company run). It therefore logs the runs it skipped, names the run it chose
        and asks for confirmation before reverting; -Force skips the prompt. Use -RunId to pick explicitly.
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Latest')]
    param(
        [Parameter(ParameterSetName = 'RunId')]      [string] $RunId,
        [Parameter(ParameterSetName = 'LedgerPath')] [string] $LedgerPath,
        [Parameter(ParameterSetName = 'Latest')]     [switch] $Latest,
        [switch] $Force,

        # Permanently purge deleted users/groups/apps from the Entra recycle bin, so
        # their names can be reused immediately (e.g. re-provisioning the same seed).
        # Irreversible: purged objects cannot be restored.
        [switch] $PurgeDeleted
    )

    if (-not $script:BtConnections) {
        throw 'Not connected. Run Connect-BadTenant365 first (revert calls live cmdlets).'
    }
    $tenantDesc = Assert-BtLabTenant

    $runsRoot = Join-Path $script:BtConfig.outputRoot 'runs'
    switch ($PSCmdlet.ParameterSetName) {
        'RunId'  { $LedgerPath = Join-Path $runsRoot $RunId }
        'Latest' {
            if (-not (Test-Path $runsRoot)) { throw "No runs found under $runsRoot" }
            $LedgerPath = $null
            $skippedRuns = @()   # newer runs that -Latest passed over (previews, already reverted, or no changes)
            foreach ($d in (Get-ChildItem -Path $runsRoot -Directory | Sort-Object Name -Descending)) {
                $f = Join-Path $d.FullName 'ledger.json'
                if (-not (Test-Path $f)) { continue }
                $l = Get-Content $f -Raw | ConvertFrom-Json
                $real = @($l.entries | Where-Object { $_.action -in 'Created','Modified' })
                if ($l.whatIf -or $l.reverted -or -not $real) { $skippedRuns += $d.Name; continue }
                $LedgerPath = $d.FullName; break
            }
            if (-not $LedgerPath) { throw "No un-reverted run with real changes found under $runsRoot." }
        }
    }

    $ledger = Get-BtLedger -Path $LedgerPath

    if ($ledger.whatIf) { throw "Run $($ledger.runId) was a -WhatIf preview; it made no changes to revert." }
    if ($ledger.reverted -and -not $Force) {
        throw "Run $($ledger.runId) was already reverted at $($ledger.reverted.atUtc). Use -Force to replay it."
    }
    if ($ledger.tenantId -and $ledger.tenantId -ne $script:BtConfig.tenantId) {
        throw "Run $($ledger.runId) belongs to tenant $($ledger.tenantId), but you are connected to $($script:BtConfig.tenantId). Refusing."
    }

    $kind = if ($ledger.kind) { $ledger.kind } else { 'Deployment' }

    # -Latest can fall through to an OLDER run when the newest run changed nothing (for example a deployment
    # of scenarios that were all already vulnerable). Say so, name the run it chose, and ask before reverting.
    if ($PSCmdlet.ParameterSetName -eq 'Latest') {
        if (@($skippedRuns).Count -gt 0) {
            $shown = @($skippedRuns | Select-Object -First 5) -join ', '
            $more = if (@($skippedRuns).Count -gt 5) { " (+$(@($skippedRuns).Count - 5) more)" } else { '' }
            Write-BtLog "-Latest passed over $(@($skippedRuns).Count) newer run(s) that made no changes, were previews, or were already reverted: $shown$more." 'INFO'
        }
        if (-not $WhatIfPreference -and -not $Force) {
            $changes = @($ledger.entries | Where-Object { $_.action -in 'Created','Modified' }).Count
            $warn = if ($kind -ne 'Deployment') { " This is a $kind run, NOT a deployment: reverting it removes the objects that run generated (for example the fictional company's users and groups)." } else { '' }
            if (-not $PSCmdlet.ShouldContinue("-Latest selected $kind run $($ledger.runId) ($changes change(s)) on $tenantDesc.$warn Revert it?", 'BadTenant365 - confirm revert')) {
                throw 'Revert not confirmed; nothing reverted. Use -RunId <id> to choose a run explicitly.'
            }
        }
    }

    Write-BtLog "Reverting $kind run $($ledger.runId) on $tenantDesc : $(@($ledger.entries).Count) ledger entr(y/ies)." 'STEP'

    # Reverse order so dependents are removed before dependencies.
    $toRevert = @($ledger.entries | Where-Object { $_.action -in @('Created','Modified') })
    [array]::Reverse($toRevert)

    $yesAll = $false; $noAll = $false
    if ($PurgeDeleted -and -not $WhatIfPreference -and -not $Force) {
        $n = @($toRevert | Where-Object { $_.action -eq 'Created' -and $_.objectType -in 'EntraUser','EntraGroup','AppRegistration' }).Count
        if ($n -and -not $PSCmdlet.ShouldContinue("Permanently purge $n deleted user/group/app object(s) from the recycle bin? This cannot be undone.", 'BadTenant365 - confirm purge', $true, [ref]$yesAll, [ref]$noAll)) {
            throw 'Purge not confirmed; nothing reverted. Re-run without -PurgeDeleted for a normal (recoverable) delete.'
        }
    }

    $results = foreach ($entry in $toRevert) { Invoke-BtRevertEntry -Entry $entry -PurgeDeleted:$PurgeDeleted }
    $results = @($results)

    $counts = ($results | Group-Object Status | ForEach-Object { "$($_.Name)=$($_.Count)" }) -join ', '
    if (-not $WhatIfPreference) {
        Set-BtLedgerReverted -Path $ledger._Path -Result $results
    }

    $level = if ($results | Where-Object Status -in 'Failed','Manual') { 'WARN' } else { 'OK' }
    Write-BtLog "Revert of run $($ledger.runId) finished: $counts" $level
    if ($level -eq 'WARN') {
        Write-BtLog 'Entries marked Manual/Failed were NOT undone - see the Detail column for the manual step.' 'WARN'
    }
    $results
}
