#!/bin/bash
# 在飞牛上把已挂载的 EmuELEC 镜像目录直接用 adb 推到安卓设备的卡上。
# 用法：nas_push_systems.sh <镜像挂载点> <设备卡根目录> <系统1> [系统2 ...]
#   ssh hermes-nas 'bash /tmp/nas_push_systems.sh /tmp/emuelec_p3 /storage/00000000-0000-0000-0000-000000000003 sfc famicom gba n64'
# 说明：
#   - 用 adb push --sync，已存在且大小相同的文件会跳过。
#   - 只处理传入的系统名；目标目录名可用 "源:目标" 映射，如 megadrive:genesis。
SRC="${1:?镜像挂载点}"; DST="${2:?设备卡根}"; shift 2

for spec in "$@"; do
  s="${spec%%:*}"
  d="${spec#*:}"
  [ "$d" = "$spec" ] && d="$s"
  if [ ! -d "$SRC/$s" ]; then echo "SKIP $s (source missing)"; continue; fi
  echo "=== $s -> $d ==="
  adb push --sync "$SRC/$s/." "$DST/$d/" 2>&1 | tail -2
  echo "  rc=$?"
done

echo '=== card usage ==='
adb shell df -h "$DST" | tail -1
