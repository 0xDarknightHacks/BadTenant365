# BadTenant365.psm1
# Root module loader. Dot-sources every Private helper and Public function,
# then exports only the public surface.
#
# Layout:
#   Private/    internal engine helpers (not exported)
#   Public/     user-facing cmdlets (exported)
#   Scenarios/  one Deploy-/Revert- function pair per scenario (dot-sourced, not exported)

$ErrorActionPreference = 'Stop'

$moduleRoot = $PSScriptRoot

# 1. Private helpers first (Public functions depend on them)
$private = @(Get-ChildItem -Path (Join-Path $moduleRoot 'Private')  -Filter '*.ps1' -ErrorAction SilentlyContinue)
# 2. Public functions
$public  = @(Get-ChildItem -Path (Join-Path $moduleRoot 'Public')   -Filter '*.ps1' -ErrorAction SilentlyContinue)
# 3. Scenario deploy/revert function pairs
$scenario = @(Get-ChildItem -Path (Join-Path $moduleRoot 'Scenarios') -Filter '*.ps1' -ErrorAction SilentlyContinue)

foreach ($file in @($private + $public + $scenario)) {
    try {
        . $file.FullName
    }
    catch {
        throw "Failed to load $($file.FullName): $_"
    }
}

# Export only the public functions (by file base name)
Export-ModuleMember -Function $public.BaseName
