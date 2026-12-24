function New-BadTenant365Deployment {
    <#
    .SYNOPSIS
        Deploys deliberately vulnerable scenarios into the connected tenant, by
        workload or scenario ID, recording every change to a run ledger.

    .DESCRIPTION
        Resilient orchestrator: reads the YAML catalogue, resolves each scenario's
        Deploy-Bt<ID> function, verifies the required workload is connected, invokes it,
        and records the outcome (Deployed / Skipped / Failed) without aborting the whole
        run. Each scenario function logs its own object-level ledger entries so that
        Remove-BadTenant365Deployment can reverse exactly what was added.

        Honours -WhatIf end to end.

    .PARAMETER Workload
        Deploy every in-scope scenario for these workloads.

    .PARAMETER ScenarioId
        Deploy only these scenario IDs.

    .PARAMETER All
        Deploy the entire catalogue.

    .PARAMETER ConfigPath
        If supplied and not already connected, connect first using this config.

    .PARAMETER Force
        Skip the one-time "deploy to this tenant?" confirmation. The lab-tenant safety
        gate (config labTenantIds + custom-domain check) still applies.

    .NOTES
        A selection is mandatory: -Workload, -ScenarioId or -All. Running with no
        selection is refused rather than deploying the whole catalogue.
        Workload accepts catalogue names or aliases (Exchange, SharePoint, Defender, ...).
        Under -WhatIf each scenario runs in preview mode: it reads current state and logs
        what it would change, without writing to the tenant.

    .EXAMPLE
        New-BadTenant365Deployment -Workload 'Exchange Online','Teams'

    .EXAMPLE
        New-BadTenant365Deployment -ScenarioId ENT-01,ENT-19 -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Workload')]
    param(
        [Parameter(ParameterSetName = 'Workload')]
        [string[]] $Workload,

        [Parameter(ParameterSetName = 'Id')]
        [string[]] $ScenarioId,

        [Parameter(ParameterSetName = 'All')]
        [switch] $All,

        [string] $ConfigPath,
        [string] $RunId,
        [switch] $Force
    )

    if ($ConfigPath -and -not $script:BtConnections) {
        Connect-BadTenant365 -ConfigPath $ConfigPath | Out-Null
    }
    if (-not $script:BtConnections) {
        throw 'Not connected. Run Connect-BadTenant365 first (or pass -ConfigPath).'
    }

    if (-not ($Workload -or $ScenarioId -or $All)) {
        throw 'Select what to deploy: -Workload <names>, -ScenarioId <ids>, or -All. Refusing to deploy the whole catalogue implicitly.'
    }
    $isWhatIf = [bool]$WhatIfPreference

    # ---- Safety gate (throws unless this is an allow-listed lab tenant) ----
    $tenantDesc = Assert-BtLabTenant

    # ---- Select scenarios ----
    $params = @{}
    if ($Workload)   { $params['Workload'] = $Workload }
    if ($ScenarioId) { $params['Id']       = $ScenarioId }
    $scenarios = @(Get-BtScenarioCatalog @params)
    if (-not $scenarios) { Write-BtLog 'No scenarios matched the selection.' 'WARN'; return }

    if (-not $isWhatIf -and -not $Force) {
        $ids = ($scenarios.id) -join ', '
        # ${tenantDesc}: a bare "$tenantDesc?" parses '?' as part of the variable name in PS7.
        # hasSecurityImpact=$true makes the prompt default to No instead of Yes.
        $yesAll = $false; $noAll = $false
        if (-not $PSCmdlet.ShouldContinue("Deploy $($scenarios.Count) deliberately vulnerable scenario(s) [$ids] to ${tenantDesc} ?", 'BadTenant365 - confirm lab tenant', $true, [ref]$yesAll, [ref]$noAll)) {
            Write-BtLog 'Deployment cancelled by operator.' 'WARN'
            return
        }
    }

    # ---- Run context ----
    $rcParams = @{ OutputRoot = $script:BtConfig.outputRoot; WhatIfRun = $isWhatIf; Kind = 'Deployment' }
    if ($RunId) { $rcParams['RunId'] = $RunId }
    $rc = New-BtRunContext @rcParams
    Write-BtLog "Run $($rc.RunId): $($scenarios.Count) scenario(s) selected. Output: $($rc.RunDir)" 'STEP'

    $summary = [System.Collections.Generic.List[object]]::new()

    foreach ($s in $scenarios) {
        $res   = Resolve-BtScenarioFunction -Id $s.id
        $needs = Get-BtRequiredSurface -WritePath $s.write_path

        # Surface availability check
        $missing = @($needs | Where-Object { -not $script:BtConnections[$_] })
        if ($missing) {
            Write-BtLog "[$($s.id)] skipped - required surface(s) not connected: $($missing -join ', ')" 'WARN'
            Add-BtLedgerEntry -ScenarioId $s.id -Action Skipped -Detail "surface not connected: $($missing -join ', ')" | Out-Null
            $summary.Add([pscustomobject]@{ Id = $s.id; Workload = $s.workload; Status = 'Skipped'; Detail = "surface: $($missing -join ',')" })
            continue
        }

        if (-not $res.DeployExists) {
            Write-BtLog "[$($s.id)] skipped - no Deploy function found ($($res.DeployName))." 'WARN'
            Add-BtLedgerEntry -ScenarioId $s.id -Action Skipped -Detail "no deploy function" | Out-Null
            $summary.Add([pscustomobject]@{ Id = $s.id; Workload = $s.workload; Status = 'Skipped'; Detail = 'no deploy fn' })
            continue
        }

        $context = [pscustomobject]@{
            Config      = $script:BtConfig
            Connections = $script:BtConnections
            Scenario    = $s
            RunContext  = $rc
            WhatIf      = $isWhatIf
        }

        # Preview runs the scenario in its own read-only WhatIf mode; a real run still
        # honours -Confirm per scenario.
        if (-not $isWhatIf -and -not $PSCmdlet.ShouldProcess("$($s.id) - $($s.title)", 'Deploy scenario')) {
            $summary.Add([pscustomobject]@{ Id = $s.id; Workload = $s.workload; Status = 'Declined'; Detail = '' })
            continue
        }

        Write-BtLog "[$($s.id)] $($s.title)" 'STEP'
        try {
            & $res.DeployName -Context $context
            $status = if ($isWhatIf) { 'WhatIf' } else { 'Deployed' }
            $summary.Add([pscustomobject]@{ Id = $s.id; Workload = $s.workload; Status = $status; Detail = '' })
        }
        catch [System.NotImplementedException] {
            Write-BtLog "[$($s.id)] not implemented yet (write-path pending validation)." 'WARN'
            Add-BtLedgerEntry -ScenarioId $s.id -Action Skipped -Detail 'not implemented' | Out-Null
            $summary.Add([pscustomobject]@{ Id = $s.id; Workload = $s.workload; Status = 'NotImplemented'; Detail = '' })
        }
        catch {
            Write-BtLog "[$($s.id)] FAILED: $_" 'ERROR'
            Add-BtLedgerEntry -ScenarioId $s.id -Action Failed -Detail "$_" | Out-Null
            $summary.Add([pscustomobject]@{ Id = $s.id; Workload = $s.workload; Status = 'Failed'; Detail = "$_" })
        }
    }

    # ---- Summary ----
    $summaryPath = Join-Path $rc.RunDir 'summary.json'
    $summary | ConvertTo-Json -Depth 5 | Set-Content -Path $summaryPath -Encoding UTF8 -WhatIf:$false
    $counts = $summary | Group-Object Status | ForEach-Object { "$($_.Name)=$($_.Count)" }
    Write-BtLog "Run $($rc.RunId) complete: $($counts -join ', ')" 'OK'
    Write-BtLog "Ledger: $($rc.LedgerPath)" 'INFO'
    $summary
}

function Get-BtRequiredSurface {
    <#
    .SYNOPSIS
        Derives the connection surface(s) a scenario needs from its write_path string.
    #>
    [CmdletBinding()]
    param([string] $WritePath)

    $needs = [System.Collections.Generic.HashSet[string]]::new()
    if ($WritePath -match 'Graph')                        { [void]$needs.Add('Graph') }
    if ($WritePath -match 'Exchange')                     { [void]$needs.Add('Exchange') }
    if ($WritePath -match 'Security & Compliance')        { [void]$needs.Add('Compliance') }
    if ($WritePath -match 'Teams')                        { [void]$needs.Add('Teams') }
    if ($WritePath -match 'SharePoint')                   { [void]$needs.Add('SharePoint') }
    if ($needs.Count -eq 0) { [void]$needs.Add('Graph') }
    , @($needs)
}
