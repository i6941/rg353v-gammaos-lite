#!/usr/bin/env bash
# 用自编 system.img + Beta3 的 vendor/system_ext/product/odm 重组 super.img。
#
# 关键参数来自 `lpdump` 读出的 Beta3 原 super（见 docs/beta3-super-lpdump.txt）：
#   分组名 rockchip_dynamic_partitions、metadata v10.0、slot count 2、max size 65536
# 设备大小取自 Beta3 的 parameter.txt：super@0x1ddc4b(0xa99000) → 11,112,448 扇区 = 5,689,573,376 B
#
# 用法：bash scripts/make_super.sh <自编system.img> <Beta3分区目录> <输出super.img> [设备字节数] [lpmake路径]
set -uo pipefail

SYSTEM_IMG="${1:?用法: make_super.sh <system.img> <beta3目录> <输出> [device-size] [lpmake]}"
BETA3_DIR="${2:?}"
OUT_IMG="${3:?}"
DEVICE_SIZE="${4:-5689573376}"
LPMAKE="${5:-/home/aosp/tree/out/host/linux-x86/bin/lpmake}"

GROUP="rockchip_dynamic_partitions"

sectors() { local sz; sz=$(stat -c %s "$1"); echo $(( (sz + 511) / 512 )); }
bytes() { stat -c %s "$1"; }

s_sys=$(bytes "$SYSTEM_IMG")
s_sext=$(bytes "$BETA3_DIR/system_ext.img")
s_ven=$(bytes "$BETA3_DIR/vendor.img")
s_prod=$(bytes "$BETA3_DIR/product.img")
s_odm=$(bytes "$BETA3_DIR/odm.img")

echo "system      $s_sys 字节"
echo "system_ext  $s_sext 字节"
echo "vendor      $s_ven 字节"
echo "product     $s_prod 字节"
echo "odm         $s_odm 字节"
echo "device size $DEVICE_SIZE 字节（$(( DEVICE_SIZE / 512 )) 扇区）"

"$LPMAKE" \
  --device-size "$DEVICE_SIZE" \
  --metadata-size 65536 \
  --metadata-slots 2 \
  --output "$OUT_IMG" \
  --group "$GROUP:$(( DEVICE_SIZE - 1048576 ))" \
  --partition "system:readonly:$s_sys:$GROUP" \
  --partition "system_ext:readonly:$s_sext:$GROUP" \
  --partition "vendor:none:$s_ven:$GROUP" \
  --partition "product:readonly:$s_prod:$GROUP" \
  --partition "odm:readonly:$s_odm:$GROUP" \
  --image "system=$SYSTEM_IMG" \
  --image "system_ext=$BETA3_DIR/system_ext.img" \
  --image "vendor=$BETA3_DIR/vendor.img" \
  --image "product=$BETA3_DIR/product.img" \
  --image "odm=$BETA3_DIR/odm.img"

rc=$?
echo "lpmake exit=$rc"
ls -l "$OUT_IMG" 2>/dev/null
exit "$rc"
