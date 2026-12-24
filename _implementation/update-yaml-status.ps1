# Rewrites the one-line `status:` field of scenarios-yaml/*.yaml after the 2026-12-24 baseline-verified pass.
# Default is a DRY RUN (prints before/after, writes nothing). Add -Apply to write.
# Only the text "E5 not run" is replaced (and the BP part of ENT-04..09 and ENT-15). Any other status text is left alone.
param([switch]$Apply)
$ErrorActionPreference = 'Stop'
$dir = Join-Path (Split-Path -Parent $PSScriptRoot) 'scenarios-yaml'
if (-not (Test-Path $dir)) { throw "Not found: $dir" }

$e5Live = 'E5 live-verified 2026-12-24 (baseline, deploy, independent read, revert, baseline)'
$map = [ordered]@{}

$liveIds = @(
  'ENT-01','ENT-02','ENT-03','ENT-04','ENT-05','ENT-06','ENT-07','ENT-08','ENT-09',
  'ENT-10A','ENT-10B','ENT-10D','ENT-10E','ENT-11','ENT-14','ENT-15','ENT-16','ENT-18','ENT-19',
  'ENT-22','ENT-23','ENT-25C','ENT-27','ENT-28',
  'EXO-01','EXO-02','EXO-03','EXO-05','EXO-06','EXO-07','EXO-08',
  'MDO-01','MDO-02','MDO-03','MDO-04','MDO-05','MDO-06','MDO-07',
  'ORG-02','PUR-01','PUR-02','PUR-03','SPO-03','SPO-05','TMS-01','TMS-02','TMS-03'
)
foreach ($id in $liveIds) { $map[$id] = $e5Live }

$map['ENT-12'] = 'E5 live-verified 2026-12-24 (security-group half only, the Microsoft 365 group setting was already open)'
$map['ENT-17'] = 'E5 live-verified 2026-12-24 (Authenticator context only)'
$map['ENT-20'] = 'E5 live-verified 2026-12-24 (4 of 10 rules changed, the rest were already weak)'
$map['MDO-10'] = 'E5 live-verified 2026-12-24 (Teams ZAP step cannot be written)'
$map['SPO-01'] = 'E5 live-verified 2026-12-24 (an unset DefaultLinkPermission reverts to View, known limit)'
$map['SPO-02'] = 'E5 live-verified 2026-12-24 (an unset DefaultLinkPermission reverts to View, known limit)'

foreach ($id in 'EXO-04','SPO-04','TMS-04') { $map[$id] = 'E5 live run found the tenant already vulnerable (no-op)' }
foreach ($id in 'ENT-21','ENT-24','MDO-12','ORG-03','PUR-05') { $map[$id] = 'E5 not run (assertion-only by design)' }
$map['ORG-04'] = 'E5 not run (no write path, previewed only)'

$bpIds = @('ENT-04','ENT-05','ENT-06','ENT-07','ENT-08','ENT-09','ENT-15')

$changed = 0; $same = 0; $problems = 0
foreach ($id in $map.Keys) {
  $f = @(Get-ChildItem -Path $dir -Filter "$id-*.yaml")
  if ($f.Count -ne 1) { Write-Host "[$id] PROBLEM: expected 1 file, found $($f.Count)"; $problems++; continue }
  $path = $f[0].FullName
  $text = [IO.File]::ReadAllText($path)
  $m = [regex]::Match($text, '(?m)^status:[^\r\n]*')
  if (-not $m.Success) { Write-Host "[$id] PROBLEM: no status line"; $problems++; continue }
  $old = $m.Value
  $new = $old
  if ($bpIds -contains $id) {
    $new = [regex]::Replace($new, '^(status:\s*)BP .*?(;\s*E5)', '${1}BP live-verified 2026-12-24${2}')
  }
  if ($new.Contains('E5 not run')) {
    $new = $new.Replace('E5 not run', $map[$id])
  }
  if ($new -eq $old) {
    Write-Host "[$id] UNCHANGED (no 'E5 not run' text found): $old"
    $same++
    continue
  }
  if ($new.Substring(7) -match ': | #') { Write-Host "[$id] PROBLEM: new status would be invalid YAML: $new"; $problems++; continue }
  Write-Host "[$id] OLD: $old"
  Write-Host "[$id] NEW: $new"
  $changed++
  if ($Apply) {
    $text = $text.Remove($m.Index, $m.Length).Insert($m.Index, $new)
    [IO.File]::WriteAllText($path, $text, [Text.UTF8Encoding]::new($false))
  }
}
Write-Host ""
Write-Host ("Changed={0} Unchanged={1} Problems={2} Mode={3}" -f $changed, $same, $problems, $(if ($Apply) { 'APPLIED' } else { 'DRY RUN' }))
