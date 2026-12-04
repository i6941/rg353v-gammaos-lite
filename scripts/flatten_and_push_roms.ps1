# 把解包出来的 ROM 目录按系统平铺，然后用 adb 推到设备卡上。
#
# 用法：
#   powershell -File scripts/flatten_and_push_roms.ps1 `
#     -Source 'E:\rg353v\roms_import\out' `
#     -Device 'd533f5221811d36' `
#     -TargetRoot '/storage/00000000-0000-0000-0000-000000000003' `
#     -Systems 'fbneo,psx'
#
# 说明：
#   - 源目录下可以有任意层子目录（例如 fbneo/FBNEO街机横版游戏甄选/*.zip），脚本会把文件平铺到 <源>\flat\<系统>\。
#   - 只搬指定扩展名，避免把封面、存档一起推上去。
#   - 平铺用 Move-Item（同盘瞬时），不额外占空间。
param(
  [Parameter(Mandatory = $true)][string]$Source,
  [Parameter(Mandatory = $true)][string]$Device,
  [Parameter(Mandatory = $true)][string]$TargetRoot,
  [string]$Systems = 'fbneo,psx'
)

$extMap = @{
  'fbneo' = @('.zip', '.7z')
  'psx'   = @('.chd', '.pbp', '.cue', '.bin', '.iso')
  'psp'   = @('.iso', '.cso', '.pbp')
  'nds'   = @('.nds', '.zip')
  'snes'  = @('.sfc', '.smc', '.zip')
  'nes'   = @('.nes', '.zip', '.fds')
  'gba'   = @('.gba', '.zip')
  'genesis' = @('.md', '.gen', '.bin', '.zip')
  'n64'   = @('.z64', '.n64', '.v64', '.zip')
}

$flatRoot = Join-Path $Source 'flat'
$results = @()

foreach ($sys in ($Systems -split ',')) {
  $sys = $sys.Trim()
  $srcDir = Join-Path $Source $sys
  if (-not (Test-Path $srcDir)) { Write-Output "跳过 $sys（源目录不存在）"; continue }
  $dstDir = Join-Path $flatRoot $sys
  New-Item -ItemType Directory -Force -Path $dstDir | Out-Null

  $exts = $extMap[$sys]
  if (-not $exts) { $exts = @('.zip') }
  $files = Get-ChildItem $srcDir -Recurse -File | Where-Object { $exts -contains $_.Extension.ToLower() }
  Write-Output ("{0}: 找到 {1} 个文件" -f $sys, $files.Count)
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
  Write-Output ("推送 {0}（{1} 个文件，{2} GB）..." -f $r.System, $r.Files, $r.GB)
  & adb -s $Device push "$local\." "$TargetRoot/$($r.System)/" 2>&1 | Select-Object -Last 2 | Write-Output
}

& adb -s $Device shell "df -h '$TargetRoot' | tail -1" | Write-Output
