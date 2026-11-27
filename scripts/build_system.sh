#!/usr/bin/env bash
# 编 GammaOS Next（A14）system.img。
# 用法：bash scripts/build_system.sh [源码目录] [并行度]
# 默认：/home/aosp/gammaos14，并行度 = 内存GB/3（上限 nproc）
# 日志：<源码目录>/build-YYYYmmdd-HHMM.log
set -uo pipefail

SRC="${1:-/home/aosp/gammaos14}"
JOBS="${2:-$(( $(free -g | awk '/^Mem:/{print $2}') / 3 ))}"
MAXJ=$(nproc)
[ "$JOBS" -gt "$MAXJ" ] && JOBS=$MAXJ
LOG="$SRC/build-$(date +%Y%m%d-%H%M).log"

cd "$SRC" || { echo "找不到源码目录 $SRC"; exit 1; }

export USE_CCACHE=1
export CCACHE_DIR=/home/aosp/.ccache
export CCACHE_EXEC=$(command -v ccache)
export LC_ALL=C
# AOSP 14 在 Ubuntu 22.04 上可用系统 python3.10；若装过独立 python 3.11 再覆盖
# export PATH=/home/aosp/toolchains/python/bin:$PATH

echo "源码: $SRC"
echo "并行: -j$JOBS（内存 $(free -g | awk '/^Mem:/{print $2}') GB，CPU $MAXJ）"
echo "日志: $LOG"

# shellcheck disable=SC1091
source build/envsetup.sh >/dev/null 2>&1 || { echo "source build/envsetup.sh 失败"; exit 1; }
lunch lineage_arm64_bvN >/dev/null 2>&1 || { echo "lunch lineage_arm64_bvN 失败"; exit 1; }

echo "开始构建：m -j$JOBS systemimage"
( m -j"$JOBS" systemimage ) 2>&1 | tee "$LOG"
rc=${PIPESTATUS[0]}

echo "----"
echo "m 退出码: $rc"
if [ "$rc" -eq 0 ]; then
  OUT="$SRC/out/target/product/arm64_bvN/system.img"
  ls -l "$OUT" 2>/dev/null
  if [ -f "$OUT" ]; then
    echo "产物: $OUT"
    echo "SDK 版本检查(应含 34):"
    grep -a "ro.build.version.sdk" "$SRC/out/target/product/arm64_bvN/system/build.prop" 2>/dev/null | head -2
  else
    echo "m 成功但未找到 system.img，检查 out/target/product/ 下的实际 product 名"
  fi
else
  echo "构建失败，错误摘要："
  grep -nE "^[^ ]*error:|FAILED:|ninja: build stopped" "$LOG" | tail -20
fi
exit "$rc"
