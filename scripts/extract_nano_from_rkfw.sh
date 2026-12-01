#!/usr/bin/env bash
# 从官方 GammaOS 镜像（.7z 归档 / RKFW 固件包）里抽出 gammaos-nano 并体检。
#
# 用途：上游已把 nano 源码转为私有子模块，本项目改用「移植官方已编译二进制」的路线。
#       本脚本把「解归档 → 解 RKFW → 拆 super → 抽 /system/bin/gammaos-nano → 静态体检」
#       固化成一条命令。
#
# 用法：
#   bash scripts/extract_nano_from_rkfw.sh <输入镜像> <工作目录> [7z 密码]
#
#   <输入镜像>  可以是：
#                - .7z / .7z.001（GammaOS 官方发布包，可能加密）
#                - RKFW 固件包（*_GammaOS_*.img，magic 为 RKFW）
#   <工作目录>  产物落在这里（需要 ~8 GB 空闲）
#   [7z 密码]   加密包时必填；公开密码写在 Release 说明的 “Archive password” 段落
#
# 依赖：7z、python3、lpunpack（默认找 $LPUNPACK，其次 AOSP out/host/linux-x86/bin）、debugfs、readelf
set -uo pipefail

SRC="${1:?用法: extract_nano_from_rkfw.sh <镜像或7z> <工作目录> [7z密码]}"
WORK="${2:?缺少工作目录}"
PASS="${3:-}"
HERE="$(cd "$(dirname "$0")" && pwd)"

need() { command -v "$1" >/dev/null 2>&1 || { echo "缺少依赖: $1" >&2; exit 1; }; }
need python3
need debugfs
need readelf

LPUNPACK="${LPUNPACK:-}"
if [ -z "$LPUNPACK" ]; then
  if command -v lpunpack >/dev/null 2>&1; then
    LPUNPACK="$(command -v lpunpack)"
  else
    for c in /home/aosp/tree/out/host/linux-x86/bin/lpunpack \
             prebuilts/extract-tools/linux-x86/bin/lpunpack ; do
      [ -x "$c" ] && LPUNPACK="$c" && break
    done
  fi
fi
[ -x "${LPUNPACK:-/nonexistent}" ] || { echo "找不到 lpunpack，请用 LPUNPACK=<路径> 指定" >&2; exit 1; }

mkdir -p "$WORK" || exit 1
IMG="$SRC"

# 1) 7z 归档
case "$SRC" in
  *.7z|*.7z.001)
    need 7z || { echo "缺少 7z" >&2; exit 1; }
    [ -n "$PASS" ] || { echo "这是加密归档，需要第 3 个参数给出密码" >&2; exit 1; }
    echo "[1/5] 解归档"
    7z x "$SRC" -o"$WORK/archive" -p"$PASS" -y >/dev/null 2>&1 || { echo "7z 解包失败（密码错或包损坏）" >&2; exit 1; }
    IMG="$(find "$WORK/archive" -maxdepth 2 -type f -name '*.img' | head -1)"
    [ -n "$IMG" ] || { echo "归档里没有 .img" >&2; exit 1; }
    ;;
esac

echo "[2/5] 识别格式: $(basename "$IMG")"
MAGIC="$(head -c 4 "$IMG" | od -An -c | tr -d ' \n')"
if [ "$MAGIC" != "R K F W" ]; then
  # 允许写成紧凑形式
  if ! head -c 4 "$IMG" | grep -q RKFW; then
    echo "不是 RKFW 固件包（magic=$MAGIC），本脚本只处理 RKFW" >&2
    exit 1
  fi
fi

echo "[3/5] 解 RKFW 分区"
python3 "$HERE/rkfw_extract.py" "$IMG" --extract "$WORK/parts" >/dev/null 2>&1 \
  || { echo "rkfw_extract.py 失败" >&2; exit 1; }
SUPER="$WORK/parts/super.img"
[ -f "$SUPER" ] || { echo "解出的分区里没有 super.img" >&2; exit 1; }
echo "      super.img $(stat -c %s "$SUPER") bytes"

echo "[4/5] 拆 super 的 system 分区"
mkdir -p "$WORK/unpacked"
"$LPUNPACK" --partition system "$SUPER" "$WORK/unpacked" >/dev/null 2>&1 \
  || { echo "lpunpack 失败" >&2; exit 1; }
SYSTEM="$WORK/unpacked/system.img"
[ -f "$SYSTEM" ] || { echo "没抽到 system.img" >&2; exit 1; }

echo "[5/5] 抽 /system/bin/gammaos-nano 并体检"
NANO="$WORK/gammaos-nano"
debugfs -R "dump /system/bin/gammaos-nano $NANO" "$SYSTEM" >/dev/null 2>&1
[ -s "$NANO" ] || { echo "system 里没有 /system/bin/gammaos-nano" >&2; exit 1; }

echo
echo "===== 结果 ====="
echo "路径     $NANO"
echo "大小     $(stat -c %s "$NANO") bytes"
echo "sha256   $(sha256sum "$NANO" | cut -d' ' -f1)"
echo
echo "--- NEEDED 依赖 ---"
readelf -d "$NANO" 2>/dev/null | grep NEEDED | sed 's/.*NEEDED//' | tr -d '[]'
echo
echo "--- persist.gammaos 属性数量 ---"
strings "$NANO" | grep -c 'persist\.gammaos\.'
echo
echo "--- 机型/属性线索（采样）---"
strings "$NANO" | grep -oE 'persist\.gammaos\.nano\.drm_displays|persist\.gammaos\.bfi\.enable|ro\.board\.platform' | sort -u
