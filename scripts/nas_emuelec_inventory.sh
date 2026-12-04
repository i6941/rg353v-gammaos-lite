#!/bin/bash
# 在飞牛（hermes-nas）上只读挂载 EmuELEC/MuOS 类整卡镜像并盘点各系统 ROM 数量。
# 用法：scp 到 NAS 后 bash 执行，参数为镜像路径。
#   scp scripts/nas_emuelec_inventory.sh hermes-nas:/tmp/
#   ssh hermes-nas 'bash /tmp/nas_emuelec_inventory.sh /vol3/1000/Download/EMUELEC_V4.8_S905L_DIY8.img'
IMG="${1:?用法: nas_emuelec_inventory.sh <镜像路径>}"
MNT=/tmp/emuelec_inv
LOOP=""

cleanup() {
  sudo -n umount "$MNT" 2>/dev/null
  [ -n "$LOOP" ] && sudo -n losetup -d "$LOOP" 2>/dev/null
  rmdir "$MNT" 2>/dev/null
}
trap cleanup EXIT

echo "=== 镜像 ==="
ls -lh "$IMG"
mkdir -p "$MNT"
LOOP=$(sudo -n losetup -f --show -P "$IMG") || { echo 'losetup 失败'; exit 1; }
echo "loop=$LOOP"

# 逐个分区尝试挂载，找到含系统目录的那个
ROOT=""
for p in "${LOOP}"p*; do
  if sudo -n mount -o ro "$p" "$MNT" 2>/dev/null; then
    if ls "$MNT" 2>/dev/null | grep -qiE '^(psp|nds|psx|nes|famicom|sfc|gba)$'; then
      ROOT="$p"; break
    fi
    sudo -n umount "$MNT"
  fi
done
if [ -z "$ROOT" ]; then echo '没找到含 ROM 的分区'; exit 1; fi
echo "ROM 分区: $ROOT"
echo

echo "=== 各系统文件数 ==="
for d in "$MNT"/*/; do
  [ -d "$d" ] || continue
  n=$(find "$d" -maxdepth 2 -type f 2>/dev/null | wc -l)
  [ "$n" -gt 0 ] && printf '  %-14s %s\n' "$(basename "$d")" "$n"
done
echo
echo "=== 容量 ==="
df -h "$MNT" | tail -1
