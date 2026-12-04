#!/bin/bash
# 在飞牛上把镜像里的系统目录打成 tar，推到设备 /data/local/tmp 后在设备端解包到卡上。
# 适合 exFAT 目标：绕过 adb push 逐文件的 fchown 失败与小文件开销。
#
# 用法：nas_push_tar.sh <镜像挂载点> <设备卡根> <系统1> [系统2 ...]
#   ssh hermes-nas 'bash /tmp/nas_push_tar.sh /tmp/emuelec_p3 /storage/00000000-0000-0000-0000-000000000003 sfc famicom gba n64'
SRC="${1:?镜像挂载点}"; DST="${2:?设备卡根}"; shift 2

if ! adb shell 'command -v tar >/dev/null 2>&1'; then
  echo 'ERROR: 设备上没有 tar（toybox tar 缺失）'
  exit 1
fi

for s in "$@"; do
  [ -d "$SRC/$s" ] || { echo "SKIP $s (source missing)"; continue; }
  TAR="/tmp/_push_$s.tar"
  echo "=== $s: 打包 ==="
  tar -C "$SRC" -cf "$TAR" "$s"
  ls -lh "$TAR"

  echo "=== $s: 推送 tar ==="
  adb push "$TAR" "/data/local/tmp/_push_$s.tar" 2>&1 | tail -1

  echo "=== $s: 设备端解包 ==="
  adb shell "mkdir -p '$DST' && tar -xf '/data/local/tmp/_push_$s.tar' -C '$DST' && echo EXTRACT_OK"
  adb shell "rm -f '/data/local/tmp/_push_$s.tar'"
  rm -f "$TAR"
  echo "  设备上数量: $(adb shell ls "$DST/$s" 2>/dev/null | wc -l)"
done

echo '=== 卡容量 ==='
adb shell df -h "$DST" | tail -1
