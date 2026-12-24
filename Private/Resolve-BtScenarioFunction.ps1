function Resolve-BtScenarioFunction {
    <#
    .SYNOPSIS
        Maps a scenario ID to its Deploy-/Revert- function names and reports which exist.
    .DESCRIPTION
        Convention: scenario ID 'ENT-01' -> function suffix 'ENT01' ->
        Deploy-BtENT01 / Revert-BtENT01. One .ps1 per scenario under /Scenarios
        defines this pair.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Id
    )

    $suffix  = $Id -replace '[^A-Za-z0-9]', ''
    $deploy  = "Deploy-Bt$suffix"
    $revert  = "Revert-Bt$suffix"

    [pscustomobject]@{
        Id            = $Id
        DeployName    = $deploy
        RevertName    = $revert
        DeployExists  = [bool](Get-Command $deploy -ErrorAction SilentlyContinue)
        RevertExists  = [bool](Get-Command $revert -ErrorAction SilentlyContinue)
    }
}

function Get-BtRevertMap {
    <#
    .SYNOPSIS
        Loads the shared per-object-type revert map (Private/RevertMap.psd1).
    #>
    [CmdletBinding()]
    param()
    if (-not $script:BtRevertMap) {
        $path = Join-Path $PSScriptRoot 'RevertMap.psd1'
        $script:BtRevertMap = Import-PowerShellDataFile -Path $path
    }
    $script:BtRevertMap
}
