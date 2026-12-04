# Flatten extracted ROM folders per system, then push to the device card with adb.
#
# Usage:
#   powershell -File scripts/flatten_and_push_roms.ps1 `
#     -Source 'E:\rg353v\roms_import\out2' `
#     -Device 'd533f5221811d36' `
#     -TargetRoot '/storage/00000000-0000-0000-0000-000000000003' `
#     -Systems 'fbneo,psx'
#
# Notes:
#   - Source may contain nested subfolders (e.g. fbneo/set1/*.zip); files are flattened into <Source>\flat\<system>.
#   - Only listed extensions are moved, so box art and save files stay behind.
#   - Move-Item on the same volume is instant and does not duplicate data.
param(
  [Parameter(Mandatory = $true)][string]$Source,
  [Parameter(Mandatory = $true)][string]$Device,
  [Parameter(Mandatory = $true)][string]$TargetRoot,
  [string]$Systems = 'fbneo,psx'
)

$extMap = @{
  'fbneo'   = @('.zip', '.7z')
  'psx'     = @('.chd', '.pbp', '.cue', '.bin', '.iso')
  'psp'     = @('.iso', '.cso', '.pbp')
  'nds'     = @('.nds', '.zip')
  'snes'    = @('.sfc', '.smc', '.zip')
  'nes'     = @('.nes', '.zip', '.fds')
  'gba'     = @('.gba', '.zip')
  'genesis' = @('.md', '.gen', '.bin', '.zip')
  'n64'     = @('.z64', '.n64', '.v64', '.zip')
}

$flatRoot = Join-Path $Source 'flat'
$results = @()

foreach ($sys in ($Systems -split ',')) {
  $sys = $sys.Trim()
  $srcDir = Join-Path $Source $sys
  if (-not (Test-Path $srcDir)) { Write-Output "SKIP $sys (source missing)"; continue }
  $dstDir = Join-Path $flatRoot $sys
  New-Item -ItemType Directory -Force -Path $dstDir | Out-Null

  $exts = $extMap[$sys]
  if (-not $exts) { $exts = @('.zip') }
  $files = Get-ChildItem $srcDir -Recurse -File | Where-Object { $exts -contains $_.Extension.ToLower() }
  Write-Output ("{0}: found {1} files" -f $sys, $files.Count)
  foreach ($f in $files) {
    $dest = Join-Path $dstDir $f.Name
    if (-not (Test-Path $dest)) { Move-Item $f.FullName $dest }
  }
  $got = (Get-ChildItem $dstDir -File | Measure-Object -Sum Length)
  $results += [pscustomobject]@{ System = $sys; Files = $got.Count; GB = [math]::Round($got.Sum / 1GB, 2) }
}

$results | Format-Table -AutoSize | Out-String | Write-Output

foreach ($r in $results) {
  $local = Join-Path $flatRoot $r.System
  Write-Output ("Pushing {0} ({1} files, {2} GB) ..." -f $r.System, $r.Files, $r.GB)
  & adb -s $Device push "$local\." "$TargetRoot/$($r.System)/" 2>&1 | Select-Object -Last 2 | Write-Output
}

Write-Output "Card usage:"
& adb -s $Device shell df -h $TargetRoot | Select-Object -Last 1 | Write-Output
