#!/system/bin/sh
# 在设备上无界面启动一个 N64 ROM，观察高清纹理包是否被真正加载。
#
# 判据（脚本会打印）：
#   - pack 目录里是否新生成了 *.hts 缓存
#   - RetroArch 进程 RSS 是否随贴图转换明显上涨
#   - 日志里有没有 hires 相关行
#
# 用法（脚本需在设备上执行，或用 adb shell < 本文件）：
#   sh test_hires_pack.sh <ROM 路径> <纹理包目录> [总时长秒数，默认 480]
#
# 例：
#   sh test_hires_pack.sh /sdcard/ROMs/n64/OOT-HD.z64 \
#      "/storage/emulated/0/RetroArch/system/hires_texture/THE LEGEND OF ZELDA"
ROM="${1:?用法: test_hires_pack.sh <ROM> <pack目录> [时长]}"
PACK="${2:?缺少纹理包目录}"
DURATION="${3:-480}"

LOG=/storage/emulated/0/Android/data/com.retroarch.aarch64/files/logs/retroarch.log
CFG=/storage/emulated/0/Android/data/com.retroarch.aarch64/files/retroarch.cfg

rm -f "$LOG"
am force-stop com.retroarch.aarch64
sleep 2
am start -n com.retroarch.aarch64/com.retroarch.browser.retroactivity.RetroActivityFuture \
  -e ROM "$ROM" -e LIBRETRO parallel_n64 -e CONFIGFILE "$CFG" > /dev/null
echo "launched $(date +%H:%M:%S)  duration=${DURATION}s"

sample() {
  T="$1"
  echo "=== ${T}s ==="
  ps -A -o NAME,RSS | grep -i retroarch
  grep MemAvailable /proc/meminfo
  HTS=$(find "$PACK" -name '*.hts' 2>/dev/null | head -2)
  echo "hts: ${HTS:-none}"
  [ -n "$HTS" ] && ls -l "$HTS" 2>/dev/null
  echo "pack files: $(find "$PACK" -type f 2>/dev/null | wc -l)"
}

ELAPSED=0
STEP=60
while [ "$ELAPSED" -lt "$DURATION" ]; do
  sleep "$STEP"
  ELAPSED=$((ELAPSED + STEP))
  sample "$ELAPSED"
  # 前 3 分钟每 60 秒一次，之后 2 分钟一次
  [ "$ELAPSED" -ge 180 ] && STEP=120
done

echo "=== 日志里 hires / 错误 ==="
grep -aiE 'hires|LoadHiRes|texture|error|fail' "$LOG" | tail -12

echo "=== 停止 ==="
am force-stop com.retroarch.aarch64
sleep 2
echo "after stop hts: $(find "$PACK" -name '*.hts' 2>/dev/null | head -2)"
