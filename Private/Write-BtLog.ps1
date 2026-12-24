function Write-BtLog {
    <#
    .SYNOPSIS
        Internal structured logger. Writes to the host and, when a run context is
        active, appends to that run's log file.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string] $Message,

        [Parameter(Position = 1)]
        [ValidateSet('INFO', 'WARN', 'ERROR', 'OK', 'STEP')]
        [string] $Level = 'INFO'
    )

    $ts   = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    $line = "[$ts] [$Level] $Message"

    switch ($Level) {
        'ERROR' { Write-Host $line -ForegroundColor Red }
        'WARN'  { Write-Host $line -ForegroundColor Yellow }
        'OK'    { Write-Host $line -ForegroundColor Green }
        'STEP'  { Write-Host $line -ForegroundColor Cyan }
        default { Write-Host $line }
    }

    if ($script:BtRunContext -and $script:BtRunContext.LogPath) {
        Add-Content -Path $script:BtRunContext.LogPath -Value $line -ErrorAction SilentlyContinue -WhatIf:$false
    }
}
