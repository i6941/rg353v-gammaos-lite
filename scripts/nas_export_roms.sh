#!/bin/bash
# 从 EmuELEC 类整卡镜像里导出指定目录，打成 tar（只读挂载，结束自动卸载）
# 用法：nas_export_roms.sh <镜像> <输出 tar> <相对路径 1> [相对路径 2 ...]
IMG="${1:?镜像}"; OUT="${2:?输出 tar}"; shift 2
MNT=/tmp/emuelec_export
LOOP=""
cleanup() { sudo -n umount "$MNT" 2>/dev/null; [ -n "$LOOP" ] && sudo -n losetup -d "$LOOP" 2>/dev/null; rmdir "$MNT" 2>/dev/null; }
trap cleanup EXIT

mkdir -p "$MNT"
LOOP=$(sudo -n losetup -f --show -P "$IMG") || exit 1

ROOT=""
for p in "${LOOP}"p*; do
  if sudo -n mount -o ro "$p" "$MNT" 2>/dev/null; then
    if ls "$MNT" 2>/dev/null | grep -qiE '^(psp|nds|psx|fbneo|sfc|famicom)$'; then ROOT="$p"; break; fi
    sudo -n umount "$MNT"
  fi
done
[ -z "$ROOT" ] && { echo '没找到 ROM 分区'; exit 1; }
echo "ROM 分区: $ROOT"

echo "=== 打包 ==="
tar -C "$MNT" -cf "$OUT" "$@"
RC=$?
echo "tar rc=$RC"
ls -lh "$OUT"
