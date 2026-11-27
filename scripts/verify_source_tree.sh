#!/usr/bin/env bash
# 校验 GammaOSNextDistribution-14 源码包与补丁是否就绪。
# 用法：bash scripts/verify_source_tree.sh [tar 路径] [解包后的目录]
# 默认：/home/aosp/gammaos14.tar.gz → /home/aosp/gammaos14
set -uo pipefail

TAR="${1:-/home/aosp/gammaos14.tar.gz}"
DEST="${2:-/home/aosp/gammaos14}"
fail=0

echo "== 1. 压缩包 =="
if [ ! -f "$TAR" ]; then echo "缺少 $TAR"; exit 1; fi
ls -l "$TAR"
echo "-- gzip 完整性（可能耗时几分钟）"
if gzip -t "$TAR"; then echo "gzip OK"; else echo "gzip 损坏：说明下载被截断，必须重下"; fail=1; fi

echo "== 2. 目录结构 =="
if [ ! -d "$DEST" ]; then
  echo "未解包：mkdir -p $DEST && tar -xzf $TAR -C $DEST --strip-components=1"
  exit 1
fi
for d in build frameworks prebuilts lineage_build_unified; do
  if [ -d "$DEST/$d" ]; then echo "OK   $d"; else echo "缺失 $d"; fail=1; fi
done
[ -f "$DEST/build.sh" ] && echo "OK   build.sh" || { echo "缺失 build.sh"; fail=1; }

echo "== 3. GammaOS 补丁是否已 apply =="
# 补丁生效时框架里应出现下面两个符号，见 docs/HANDOFF.md §2.3
for sym in show_overlay app_launched; do
  n=$(grep -rl "$sym" "$DEST/frameworks/base/services" 2>/dev/null | wc -l)
  echo "$sym 命中文件数: $n"
  [ "$n" -gt 0 ] || { echo "警告：$sym 未命中，补丁可能没 apply"; }
done

echo "== 4. 关键版本信息 =="
grep -R "^PLATFORM_VERSION" "$DEST/build/make/core/version_defaults.mk" 2>/dev/null | head -3
echo "提交号（tar 包无 .git，记录自交接文档）: fb4ecbf9ec"

echo
if [ "$fail" -eq 0 ]; then echo "结论：源码就绪，可以开始 lunch/m"; else echo "结论：存在问题，先修再编"; fi
exit "$fail"
