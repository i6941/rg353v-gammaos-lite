#!/bin/bash
# 在 WSL 里以 root 挂载 GSI ext4 镜像，便于批量增删（比 debugfs 好用）
# 用法: wsl -u root bash /mnt/d/workspace/353v/scripts/mount_img.sh <img> mount|umount
set -euo pipefail
IMG="${1:?img path}"
ACT="${2:-mount}"
MP=/mnt/x353

case "$ACT" in
  mount)
    LOOP=$(losetup -f --show "$IMG")
    echo "LOOP=$LOOP"
    mkdir -p "$MP"
    mount -o rw "$LOOP" "$MP"
    echo "MOUNT_OK $MP"
    ;;
  umount)
    umount "$MP" 2>/dev/null || true
    # 释放所有指向该镜像的 loop
    for d in $(losetup -j "$IMG" | cut -d: -f1); do losetup -d "$d"; done
    echo "UMOUNT_OK"
    ;;
  *)
    echo "usage: mount_img.sh <img> mount|umount" >&2; exit 2 ;;
esac
