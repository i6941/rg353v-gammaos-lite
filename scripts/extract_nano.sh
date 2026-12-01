#!/usr/bin/env bash
# 从任意 GammaOS 官方/社区镜像里抽出 gammaos-nano 并做静态体检。
#
# 背景：上游自 2026-11 起把 gammaos-nano 转为私有子模块，本项目改为「移植官方已编译二进制」。
# 本脚本把「解归档 → 解固件 → 拆分区 → 抽 /system/bin/gammaos-nano → 体检」固化成一条命令。
#
# 用法：
#   bash scripts/extract_nano.sh <输入> <工作目录> [7z 密码]
#
#   <输入> 支持四种：
#     *.7z / *.7z.001   官方发布包（可能加密，密码写在第 3 个参数）
#     *.xz              社区镜像（如 llj503 的 pocketAis-*.img.xz）
#     *.img (RKFW)      Rockchip 固件包（magic 为 RKFW）
#     *.img (GPT)       整盘镜像（自动找 system 分区）
#   <工作目录>  产物落在这里（需 ~10 GB 空闲）
#
# 依赖：7z(可选)、xz、python3、lpunpack、debugfs、readelf、losetup(可选)
set -uo pipefail

SRC="${1:?用法: extract_nano.sh <输入> <工作目录> [7z密码]}"
WORK="${2:?缺少工作目录}"
PASS="${3:-}"
HERE="$(cd "$(dirname "$0")" && pwd)"

need() { command -v "$1" >/dev/null 2>&1 || { echo "缺少依赖: $1" >&2; exit 1; }; }
need python3; need debugfs; need readelf
mkdir -p "$WORK" || exit 1

LPUNPACK="${LPUNPACK:-}"
if [ -z "$LPUNPACK" ]; then
  if command -v lpunpack >/dev/null 2>&1; then LPUNPACK="$(command -v lpunpack)"
  else
    for c in /home/aosp/tree/out/host/linux-x86/bin/lpunpack prebuilts/extract-tools/linux-x86/bin/lpunpack; do
      [ -x "$c" ] && LPUNPACK="$c" && break
    done
  fi
fi

IMG="$SRC"

# ---- 1) 归档 ----
case "$SRC" in
  *.xz)
    need xz
    echo "[1/5] 解压 xz"
    IMG="$WORK/$(basename "${SRC%.xz}")"
    [ -s "$IMG" ] || xz -dc "$SRC" > "$IMG" || { echo "xz 解压失败" >&2; exit 1; }
    ;;
  *.7z|*.7z.001)
    need 7z
    [ -n "$PASS" ] || { echo "加密归档需要第 3 个参数（密码）" >&2; exit 1; }
    echo "[1/5] 解 7z"
    7z x "$SRC" -o"$WORK/archive" -p"$PASS" -y >/dev/null 2>&1 || { echo "7z 解包失败（密码错/包损坏）" >&2; exit 1; }
    IMG="$(find "$WORK/archive" -maxdepth 2 -type f -name '*.img' | head -1)"
    [ -n "$IMG" ] || { echo "归档里没有 .img" >&2; exit 1; }
    ;;
  *)
    echo "[1/5] 输入已是镜像"
    ;;
esac

# ---- 2) 格式判定 ----
echo "[2/5] 判定格式: $(head -c 4 "$IMG" | tr -d '\0')"
NANO=""

if head -c 4 "$IMG" | grep -q RKFW; then
  # ---- 2a) RKFW 固件包 ----
  echo "[3/5] 解 RKFW 分区"
  python3 "$HERE/rkfw_extract.py" "$IMG" --extract "$WORK/parts" >/dev/null 2>&1 || { echo "rkfw_extract.py 失败" >&2; exit 1; }
  SUPER="$WORK/parts/super.img"
  [ -f "$SUPER" ] || { echo "解出的分区里没有 super.img" >&2; exit 1; }
  echo "[4/5] 拆 super 的 system"
  mkdir -p "$WORK/unpacked"
  "$LPUNPACK" --partition system "$SUPER" "$WORK/unpacked" >/dev/null 2>&1 || { echo "lpunpack 失败" >&2; exit 1; }
  NANO_SRC="$WORK/unpacked/system.img"
else
  # ---- 2b) 整盘镜像：用 loop 设备找 /system/bin/gammaos-nano ----
  echo "[3/5] 扫描分区（loop 设备）"
  need sgdisk
  LOOP="$(losetup -f --show -P "$IMG" 2>/dev/null || true)"
  if [ -n "$LOOP" ]; then
    echo "      loop=$LOOP"
    # 只信 blkid 认定的 ext4 分区；debugfs 的退出码不可靠（失败也返回 0），
    # 所以用「列目录 + grep 文件名」来判断，而不是 stat 的返回码。
    for p in "${LOOP}"p*; do
      [ -e "$p" ] || continue
      t="$(blkid -o value -s TYPE "$p" 2>/dev/null)"
      [ "$t" = "ext4" ] || continue
      if debugfs -R "ls -l /system/bin" "$p" 2>/dev/null | grep -q 'gammaos-nano'; then
        echo "      命中: $p (/system/bin)"; NANO_SRC="$p"; NANO_PREFIX="/system/bin"; break
      fi
      if debugfs -R "ls -l /bin" "$p" 2>/dev/null | grep -q 'gammaos-nano'; then
        echo "      命中: $p (/bin)"; NANO_SRC="$p"; NANO_PREFIX="/bin"; break
      fi
    done
  fi
  [ -n "$NANO_SRC" ] || { echo "整盘镜像里没找到 /system/bin/gammaos-nano" >&2; exit 1; }
fi

# ---- 3) 抽取 ----
echo "[5/5] 抽 gammaos-nano 并体检"
NANO="$WORK/gammaos-nano"
rm -f "$NANO"
debugfs -R "dump ${NANO_PREFIX:-/system/bin}/gammaos-nano $NANO" "$NANO_SRC" >/dev/null 2>&1
[ -s "$NANO" ] || { echo "抽取失败" >&2; exit 1; }
[ -n "${LOOP:-}" ] && losetup -d "$LOOP" 2>/dev/null

echo
echo "===== 结果 ====="
echo "路径     $NANO"
echo "大小     $(stat -c %s "$NANO") bytes"
echo "sha256   $(sha256sum "$NANO" | cut -d' ' -f1)"
echo
echo "--- NEEDED 依赖 ---"
readelf -d "$NANO" 2>/dev/null | grep NEEDED | sed -E 's/.*Shared library: \[(.*)\]/\1/' 
echo
echo "--- persist.gammaos 属性数量 ---"
strings "$NANO" | grep -c 'persist\.gammaos\.'
echo
echo "--- 关键属性是否具备 ---"
for k in persist.gammaos.nano.drm_displays persist.gammaos.bfi.enable persist.gammaos.nano.theme; do
  if strings "$NANO" | grep -q "$k"; then echo "有   $k"; else echo "无   $k"; fi
done
