# READ-ONLY audit: which cmdlet names called unqualified in Scenarios/, Private/ and Public/ resolve to MORE THAN ONE module
# in the CURRENT session (Exchange and Compliance proxy modules, MicrosoftTeams, PnP, Microsoft.Graph, built-ins).
# Run it in a pwsh session where the module is imported and Connect-BadTenant365 has connected every workload.
# Writes nothing, changes nothing in any tenant.
$root = Split-Path -Parent $PSScriptRoot
$dirs = 'Scenarios', 'Private', 'Public' | ForEach-Object { Join-Path $root $_ } | Where-Object { Test-Path $_ }
$files = @(Get-ChildItem -Path $dirs -Filter *.ps1 -File -Recurse)

$own = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
$sites = [System.Collections.Generic.List[object]]::new()
$parseErrors = 0

foreach ($f in $files) {
    $tokens = $null; $errs = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errs)
    if ($errs -and $errs.Count -gt 0) { $parseErrors++; Write-Host "PARSE ERROR in $($f.Name): $($errs[0].Message)" }
    foreach ($fd in $ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { [void]$own.Add($fd.Name) }
    foreach ($c in $ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.CommandAst] }, $true)) {
        $n = $c.GetCommandName()
        if ([string]::IsNullOrWhiteSpace($n)) { continue }
        if ($n.Contains('\') -or $n.Contains('/')) { continue }   # already module-qualified or a path
        $sites.Add([pscustomobject]@{ Name = $n; File = $f.Name; Line = $c.Extent.StartLineNumber })
    }
}

$collisions = [System.Collections.Generic.List[object]]::new()
$unresolved = [System.Collections.Generic.List[string]]::new()
$resolved = 0
foreach ($g in ($sites | Group-Object Name)) {
    $n = $g.Name
    if ($own.Contains($n)) { continue }
    $all = @(Get-Command -Name $n -All -ErrorAction SilentlyContinue)
    if ($all.Count -eq 0) { $unresolved.Add($n); continue }
    $resolved++
    $mods = @($all | ForEach-Object { if ($_.ModuleName) { $_.ModuleName } else { '(built-in)' } } | Sort-Object -Unique)
    if ($mods.Count -lt 2) { continue }
    $winner = (Get-Command -Name $n -ErrorAction SilentlyContinue | Select-Object -First 1).ModuleName
    $where = ($g.Group | Select-Object -First 8 | ForEach-Object { "$($_.File):$($_.Line)" }) -join ' '
    $collisions.Add([pscustomobject]@{ Name = $n; Modules = ($mods -join ', '); Winner = $winner; Calls = $g.Count; Where = $where })
}

Write-Host ''
Write-Host ("Files scanned: {0} (parse errors: {1}); unqualified call sites: {2}; distinct names resolved in this session: {3}; unresolved names: {4}; own functions skipped: {5}" -f $files.Count, $parseErrors, $sites.Count, $resolved, $unresolved.Count, $own.Count)
Write-Host ("Names resolving to more than one module: {0}" -f $collisions.Count)
$collisions | Sort-Object Name | Format-List Name, Modules, Winner, Calls, Where
Write-Host ''
Write-Host 'Unresolved names (not loaded in this session, so not checked):'
Write-Host (($unresolved | Sort-Object -Unique) -join ', ')
