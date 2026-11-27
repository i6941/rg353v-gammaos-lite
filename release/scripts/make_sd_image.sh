#!/usr/bin/env bash
# 按 RG353V 的分区布局拼 SD 卡 raw 镜像（路线 B：自建 GPT）。
#
# 布局依据：
#   - Beta3 的 parameter.txt（eMMC GPT）：misc@0x8000 dtbo@0xa000 vbmeta@0xc000 boot@0xc800
#     recovery@0x2544b backup@0x5544b cache@0x11544b metadata@0x1d544b baseparameter@0x1dd44b
#     super@0x1ddc4b(0xa99000)
#   - dArkOS（能在 RG353V 从 SD 启动）：uboot@16384、resource@24576
#   - Rockchip BootROM 从 SD 的 LBA64 读 idbloader（MiniLoaderAll.bin）
#
# 用法：bash scripts/make_sd_image.sh <beta3目录> <super.img> <输出镜像> [总扇区数]
#   默认总扇区 = 33,554,432（16 GiB），userdata 吃掉剩余空间。
set -uo pipefail

B3="${1:?用法: make_sd_image.sh <beta3目录> <super.img> <输出> [总扇区]}"
SUPER="${2:?}"
OUT="${3:?}"
TOTAL_SECTORS="${4:-33554432}"

truncate -s $(( TOTAL_SECTORS * 512 )) "$OUT" || exit 1

# 分区表：用自带 Python 写 GPT（sgdisk 会强制 2048 扇区对齐并拒绝显式边界）
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
python3 "$SCRIPT_DIR/make_gpt.py" "$OUT" "$TOTAL_SECTORS" || { echo "写 GPT 失败"; exit 1; }

write_at() {  # <文件> <起始扇区> <最大扇区数> <描述>
  local src="$1" start="$2" max="$3" what="$4"
  [ -f "$src" ] || { echo "跳过（缺文件）: $src"; return 0; }
  local sz; sz=$(stat -c %s "$src")
  local secs=$(( (sz + 511) / 512 ))
  if [ "$secs" -gt "$max" ]; then
    echo "警告: $what 需要 $secs 扇区，分区只有 $max 扇区"
  fi
  dd if="$src" of="$OUT" bs=512 seek="$start" conv=notrunc status=none
  echo "写入 $what: $secs 扇区 @ $start"
}

echo "== 写 idbloader（BootROM 从 LBA64 读）=="
write_at "$B3/bootloader.img" 64 888 "MiniLoaderAll"

echo "== 写各分区 =="
write_at "$B3/uboot.img"        16384  8192     uboot
write_at "$B3/misc.img"         32768  8192     misc
write_at "$B3/dtbo.img"         40960  8192     dtbo
write_at "$B3/vbmeta.img"       49152  2048     vbmeta
write_at "$B3/boot.img"         51200  102400   boot
write_at "$B3/recovery.img"     152652 196608   recovery
write_at "$B3/baseparameter.img" 1954892 2048   baseparameter
write_at "$SUPER"               1956940 11112448 super

echo "== 结果 =="
ls -l "$OUT"
sgdisk -p "$OUT"
