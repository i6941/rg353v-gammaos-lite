# 生成 RKFW 刷机包（只含 loader + parameter + super），并用 RKImageMaker 自检。
# 用法：powershell -File scripts/make_rkfw.ps1 -Loader <boot.bin> -Parameter <parameter.txt> -Super <super.img> -Out <out_rkfw.img> [-Chip RK3568]
param(
    [Parameter(Mandatory=$true)][string]$Loader,
    [Parameter(Mandatory=$true)][string]$Parameter,
    [Parameter(Mandatory=$true)][string]$Super,
    [Parameter(Mandatory=$true)][string]$Out,
    [string]$Chip = 'RK3568',
    [string]$ToolDir = 'D:\rg353v\RKDevTool_Release_v2.96\bin'
)

$ErrorActionPreference = 'Stop'
$tab = [char]9
$work = Join-Path ([System.IO.Path]::GetDirectoryName($Out)) 'rkfw_build'
Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path (Join-Path $work 'Image') | Out-Null

Copy-Item $Loader    (Join-Path $work 'Image\MiniLoaderAll.bin') -Force
Copy-Item $Parameter (Join-Path $work 'Image\parameter.txt')     -Force
Copy-Item $Super     (Join-Path $work 'Image\super.img')          -Force

$lines = @(
  '# NAME      Relative path',
  'package-file    package-file',
  ('bootloader' + $tab + 'Image/MiniLoaderAll.bin'),
  ('parameter' + $tab + 'Image/parameter.txt'),
  'super      Image/super.img'
)
Set-Content -Path (Join-Path $work 'package-file') -Value $lines -Encoding ASCII

$rkaf = [System.IO.Path]::ChangeExtension($Out, '.rkaf.img')
Remove-Item $rkaf, $Out -Force -ErrorAction SilentlyContinue

& (Join-Path $ToolDir 'AFPTool.exe') -pack $work $rkaf | Select-Object -Last 2
& (Join-Path $ToolDir 'RKImageMaker.exe') "-$Chip" (Join-Path $work 'Image\MiniLoaderAll.bin') $rkaf $Out -os_type:ANDROIDOS -storage:EMMC | Select-Object -Last 2

Write-Output ('rkfw=' + $Out + ' size=' + (Get-Item $Out).Length)

$ud = Join-Path $work 'unpack_check'
New-Item -ItemType Directory -Force -Path $ud | Out-Null
& (Join-Path $ToolDir 'RKImageMaker.exe') -unpack $Out $ud | Select-Object -Last 3
