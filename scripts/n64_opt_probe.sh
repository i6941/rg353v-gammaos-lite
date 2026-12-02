#!/system/bin/sh
# RG353V · 验证一个核心选项是否真的被 RetroArch 读取（在设备上运行）
#
# 原理：把指定 key 改成指定 value，无人值守启动 ROM，抓日志里匹配 pattern 的行，
# 最后无论如何都恢复原文件。适合验证 .opt / 全局 core-options 哪一份在生效。
#
# 用法：
#   adb push scripts/n64_opt_probe.sh /data/local/tmp/
#   adb shell "sh /data/local/tmp/n64_opt_probe.sh '<opt文件>' '<ROM>' '<key>' '<value>' '<日志匹配正则>' [核心名] [等待秒数]"
#
# 例（验证 aspect 是否生效，期望日志变成 1.777）：
#   adb shell "sh /data/local/tmp/n64_opt_probe.sh \
#     '/storage/emulated/0/Android/data/com.retroarch.aarch64/files/retroarch-core-options.cfg' \
#     '/sdcard/ROMs/n64/OOT-HD.z64' 'mupen64plus-aspect' '16:9' 'Geometry' parallel_n64 25"
OPT="${1:?缺少 opt 文件}"
ROM="${2:?缺少 ROM}"
KEY="${3:?缺少 key}"
VAL="${4:?缺少 value}"
PAT="${5:-Geometry}"
CORE="${6:-parallel_n64}"
WAIT="${7:-25}"

LOG=/storage/emulated/0/Android/data/com.retroarch.aarch64/files/logs/retroarch.log
CFG=/storage/emulated/0/Android/data/com.retroarch.aarch64/files/retroarch.cfg
BAK=/data/local/tmp/opt_probe_backup

if [ ! -f "$OPT" ]; then echo "ERROR: 找不到 $OPT"; exit 1; fi

echo "改前: $(grep -E "^$KEY" "$OPT")"
cp -f "$OPT" "$BAK"
if grep -q "^$KEY = " "$OPT"; then
  sed -i "s|^$KEY = .*|$KEY = \"$VAL\"|" "$OPT"
else
  printf '%s = "%s"\n' "$KEY" "$VAL" >> "$OPT"
fi
chown 10142:1078 "$OPT" 2>/dev/null
echo "改后: $(grep -E "^$KEY" "$OPT")"

rm -f "$LOG"
am force-stop com.retroarch.aarch64
sleep 2
am start -n com.retroarch.aarch64/com.retroarch.browser.retroactivity.RetroActivityFuture \
  -e ROM "$ROM" -e LIBRETRO "$CORE" -e CONFIGFILE "$CFG" > /dev/null
sleep "$WAIT"

echo "=== 日志匹配 /$PAT/ ==="
grep -aE "$PAT" "$LOG" | head -3

am force-stop com.retroarch.aarch64
cp -f "$BAK" "$OPT"
chown 10142:1078 "$OPT" 2>/dev/null
echo "已还原: $(grep -E "^$KEY" "$OPT")"
