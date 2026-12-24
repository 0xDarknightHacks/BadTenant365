function New-BtRunContext {
    <#
    .SYNOPSIS
        Creates a run folder and initialises the per-run ledger.
    .DESCRIPTION
        Every deployment run gets its own folder under <OutputRoot>/runs/<run-id>/
        containing:
          ledger.json  - append-only record of every object created/changed, used by
                         Remove-BadTenant365Deployment to reverse only what was added.
          run.log      - human-readable log.
        The ledger is the single source of truth for revert; scenarios never undo
        by guesswork.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $OutputRoot,

        [string] $RunId = ('run-{0}' -f (Get-Date).ToString('yyyyMMdd-HHmmss-fff')),

        # Marks a preview run. Its ledger is still written (local files only, needed so
        # the run can record Skipped/NotImplemented outcomes) but revert ignores it.
        [switch] $WhatIfRun,

        # What produced this run: Deployment | Company
        [string] $Kind = 'Deployment'
    )

    $runDir = Join-Path (Join-Path $OutputRoot 'runs') $RunId
    # -WhatIf:$false - these are local bookkeeping files, never tenant changes.
    New-Item -ItemType Directory -Path $runDir -Force -WhatIf:$false | Out-Null

    $ledgerPath = Join-Path $runDir 'ledger.json'
    $logPath    = Join-Path $runDir 'run.log'

    $ledger = [ordered]@{
        runId      = $RunId
        tool       = 'BadTenant365'
        version    = [string]$ExecutionContext.SessionState.Module.Version
        startedUtc = (Get-Date).ToUniversalTime().ToString('o')
        tenantId   = $script:BtConfig.tenantId
        kind       = $Kind
        whatIf     = [bool]$WhatIfRun
        reverted   = $null
        entries    = @()
    }
    $ledger | ConvertTo-Json -Depth 8 | Set-Content -Path $ledgerPath -Encoding UTF8 -WhatIf:$false

    $script:BtRunContext = [pscustomobject]@{
        RunId      = $RunId
        RunDir     = $runDir
        LedgerPath = $ledgerPath
        LogPath    = $logPath
        WhatIf     = [bool]$WhatIfRun
        # In-memory copy so each entry is an append + one write, not a full re-read.
        Ledger     = $ledger
        Entries    = [System.Collections.Generic.List[object]]::new()
    }
    $script:BtRunContext
}

function Add-BtLedgerEntry {
    <#
    .SYNOPSIS
        Appends one entry to the active run ledger.
    .PARAMETER ScenarioId
        The scenario that produced this change (e.g. ENT-19).
    .PARAMETER Action
        What happened: Created | Modified | Skipped | Failed.
    .PARAMETER ObjectType
        Revert-map key describing the kind of object touched (e.g. ConditionalAccessPolicy,
        EntraUser, HostedOutboundSpamFilterPolicy, SPOTenantSetting).
    .PARAMETER ObjectId
        Identifier used to find the object again on revert.
    .PARAMETER PriorState
        For Modified actions: the original value(s), so revert can restore them.
    .PARAMETER Detail
        Free-form note (error text for Failed, description otherwise).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $ScenarioId,
        [Parameter(Mandatory)] [ValidateSet('Created','Modified','Skipped','Failed')] [string] $Action,
        [string] $ObjectType,
        [string] $ObjectId,
        $PriorState,
        [string] $Detail
    )

    if (-not $script:BtRunContext) { throw 'No active run context. Call New-BtRunContext first.' }

    $entry  = [pscustomobject]@{
        timestampUtc = (Get-Date).ToUniversalTime().ToString('o')
        scenarioId   = $ScenarioId
        action       = $Action
        objectType   = $ObjectType
        objectId     = $ObjectId
        priorState   = $PriorState
        detail       = $Detail
    }
    $rc = $script:BtRunContext
    $rc.Entries.Add($entry)
    $rc.Ledger['entries'] = @($rc.Entries)
    $rc.Ledger | ConvertTo-Json -Depth 12 | Set-Content -Path $rc.LedgerPath -Encoding UTF8 -WhatIf:$false
    $entry
}

function Get-BtLedger {
    <#
    .SYNOPSIS
        Reads a ledger by run folder or explicit ledger path.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )
    if (Test-Path $Path -PathType Container) { $Path = Join-Path $Path 'ledger.json' }
    if (-not (Test-Path $Path)) { throw "Ledger not found: $Path" }
    $l = Get-Content -Path $Path -Raw | ConvertFrom-Json
    $l | Add-Member -NotePropertyName _Path -NotePropertyValue $Path -Force -PassThru
}

function Set-BtLedgerReverted {
    <#
    .SYNOPSIS
        Stamps a ledger as reverted so it is not replayed a second time.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string] $Path, [Parameter(Mandatory)] $Result)
    $l = Get-Content -Path $Path -Raw | ConvertFrom-Json
    $l | Add-Member -NotePropertyName reverted -NotePropertyValue ([pscustomobject]@{
        atUtc  = (Get-Date).ToUniversalTime().ToString('o')
        result = $Result
    }) -Force
    $l | ConvertTo-Json -Depth 12 | Set-Content -Path $Path -Encoding UTF8 -WhatIf:$false
}
