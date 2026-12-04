#!/bin/bash
# 在飞牛上把 K30games 里的 APK 逐个 adb install 到设备，并打印结果。
# 用法：nas_install_apks.sh <目录> <apk 文件名 1> [文件名 2 ...]
DIR="${1:?目录}"; shift
for f in "$@"; do
  echo "=== $f"
  if [ ! -f "$DIR/$f" ]; then echo "  MISSING"; continue; fi
  out=$(adb install -r "$DIR/$f" 2>&1 | tail -3)
  echo "$out" | sed 's/^/  /'
done
echo '=== 设备剩余空间 ==='
adb shell df -h /data | tail -1
