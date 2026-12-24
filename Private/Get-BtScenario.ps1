function Get-BtScenarioRoot {
    <#
    .SYNOPSIS
        Returns the absolute path to the scenarios-yaml catalogue folder.
    #>
    [CmdletBinding()]
    param()
    Join-Path (Split-Path $PSScriptRoot -Parent) 'scenarios-yaml'
}

function ConvertFrom-BtYaml {
    <#
    .SYNOPSIS
        Parses a scenario YAML file into a PSCustomObject.
    .DESCRIPTION
        Prefers the 'powershell-yaml' module (ConvertFrom-Yaml). If it is not
        installed, falls back to a minimal parser that understands the flat,
        two-level structure used by BadTenant365 scenario files (enough for the
        metadata-only v0 schema). Install powershell-yaml for full fidelity.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    if (Get-Command ConvertFrom-Yaml -ErrorAction SilentlyContinue) {
        return (Get-Content -Path $Path -Raw | ConvertFrom-Yaml)
    }

    # ---- Minimal fallback parser (BadTenant365 v0 schema only) ----
    # Handles nested mappings and block lists ("- item"), including lists written at the
    # same indent as their key (the style PyYAML emits), and simple flow lists ([], [a, b]).
    function ConvertFrom-BtYamlScalar([string] $v) {
        $v = $v.Trim()
        if ($v -eq '' -or $v -eq 'null' -or $v -eq '~') { return $null }
        if (($v.StartsWith("'") -and $v.EndsWith("'")) -or ($v.StartsWith('"') -and $v.EndsWith('"'))) { return $v.Substring(1, $v.Length - 2) }
        if ($v.StartsWith('[') -and $v.EndsWith(']')) {
            # Flow list: [] or [a, 'b', "c"]
            $inner = $v.Substring(1, $v.Length - 2).Trim()
            if ($inner -eq '') { return ,@() }
            return ,@($inner -split ',' | ForEach-Object { ConvertFrom-BtYamlScalar $_ })
        }
        if ($v -eq 'true') { return $true }
        if ($v -eq 'false') { return $false }
        $v
    }

    $root  = [ordered]@{}
    $stack = [System.Collections.Generic.List[object]]::new()
    $stack.Add([pscustomobject]@{ Indent = -1; Obj = $root; Parent = $null; Key = $null })

    foreach ($raw in Get-Content -Path $Path) {
        if ($raw -match '^\s*#' -or $raw.Trim() -eq '') { continue }
        $indent = ($raw -replace '\S.*$', '').Length
        $line   = $raw.Trim()

        if ($line -match '^-\s*(.*)$') {
            $item = $Matches[1]
            while ($stack.Count -gt 1 -and $stack[$stack.Count - 1].Indent -gt $indent) { $stack.RemoveAt($stack.Count - 1) }
            $frame = $stack[$stack.Count - 1]
            if ($frame.Obj -is [System.Collections.IDictionary] -and $frame.Obj.Count -eq 0 -and $frame.Parent) {
                $list = [System.Collections.Generic.List[object]]::new()
                $frame.Parent[$frame.Key] = $list
                $frame.Obj = $list
            }
            if ($frame.Obj -is [System.Collections.IList]) { $frame.Obj.Add((ConvertFrom-BtYamlScalar $item)) }
            continue
        }

        if ($line -match '^([\w-]+):\s*(.*)$') {
            $key = $Matches[1]; $val = $Matches[2]
            while ($stack.Count -gt 1 -and $stack[$stack.Count - 1].Indent -ge $indent) { $stack.RemoveAt($stack.Count - 1) }
            $container = $stack[$stack.Count - 1].Obj
            if ($val.Trim() -eq '') {
                $child = [ordered]@{}
                $container[$key] = $child
                $stack.Add([pscustomobject]@{ Indent = $indent; Obj = $child; Parent = $container; Key = $key })
            }
            else {
                $container[$key] = ConvertFrom-BtYamlScalar $val
            }
        }
    }

    # Nested ordered dictionaries -> PSCustomObjects so dotted access works like powershell-yaml.
    function ConvertTo-BtObject($o) {
        if ($o -is [System.Collections.IDictionary]) {
            $h = [ordered]@{}; foreach ($k in $o.Keys) { $h[$k] = ConvertTo-BtObject $o[$k] }; return [pscustomobject]$h
        }
        if ($o -is [System.Collections.IList]) { return ,@($o | ForEach-Object { ConvertTo-BtObject $_ }) }
        $o
    }
    return (ConvertTo-BtObject $root)
}

function Get-BtScenario {
    <#
    .SYNOPSIS
        Loads a single scenario definition by file path or scenario ID.
    #>
    [CmdletBinding(DefaultParameterSetName = 'ById')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'ByPath')]
        [string] $Path,

        [Parameter(Mandatory, ParameterSetName = 'ById')]
        [string] $Id
    )

    if ($PSCmdlet.ParameterSetName -eq 'ById') {
        $Path = Get-ChildItem -Path (Get-BtScenarioRoot) -Filter "$Id-*.yaml" |
                Select-Object -First 1 -ExpandProperty FullName
        if (-not $Path) { throw "No scenario file found for ID '$Id'." }
    }

    $obj = ConvertFrom-BtYaml -Path $Path
    $obj | Add-Member -NotePropertyName _SourceFile -NotePropertyValue $Path -Force -PassThru
}

function Resolve-BtWorkloadName {
    <#
    .SYNOPSIS
        Maps user-friendly workload names/aliases to the catalogue's 'workload' values.
        Throws on anything unrecognised so a typo never silently selects nothing.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string[]] $Name)

    $map = [ordered]@{
        'Entra ID'                = @('entra id','entra','entraid','aad','azuread','azure ad','graph','org')
        'Exchange Online'         = @('exchange online','exchange','exo')
        'Defender for Office 365' = @('defender for office 365','defender','mdo','eop')
        'SharePoint/OneDrive'     = @('sharepoint/onedrive','sharepoint','spo','onedrive','odb')
        'Teams'                   = @('teams','tms','microsoft teams')
        'Purview'                 = @('purview','pur','compliance')
    }
    foreach ($n in $Name) {
        $hit = $map.Keys | Where-Object { $n.Trim().ToLower() -in $map[$_] } | Select-Object -First 1
        if (-not $hit) { throw "Unknown workload '$n'. Valid: $($map.Keys -join ', ') (aliases such as Exchange, SharePoint, Defender, MDO accepted)." }
        $hit
    }
}

function Get-BtScenarioCatalog {
    <#
    .SYNOPSIS
        Returns the full scenario catalogue, optionally filtered by workload or ID.
    .PARAMETER Workload
        One or more workload display names (e.g. 'Entra ID', 'Exchange Online',
        'Defender for Office 365', 'SharePoint/OneDrive', 'Teams', 'Purview').
    .PARAMETER Id
        One or more scenario IDs (e.g. ENT-01, EXO-03).
    #>
    [CmdletBinding()]
    param(
        [string[]] $Workload,
        [string[]] $Id
    )

    if ($Workload) { $Workload = @(Resolve-BtWorkloadName -Name $Workload | Select-Object -Unique) }
    if ($Id)       { $Id       = @($Id | ForEach-Object { $_.Trim().ToUpper() }) }

    $files = Get-ChildItem -Path (Get-BtScenarioRoot) -Filter '*.yaml' | Sort-Object Name
    foreach ($f in $files) {
        $s = Get-BtScenario -Path $f.FullName
        if ($Id       -and ($s.id       -notin $Id))       { continue }
        if ($Workload -and ($s.workload -notin $Workload)) { continue }
        $s
    }
}
