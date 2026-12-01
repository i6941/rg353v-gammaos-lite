#!/system/bin/sh
# 两种电源档：
#   balance（默认）：schedutil + 1800MHz，DMC（DRAM）地板放开
#   perf          ：performance + 1992MHz，DMC 钉在 780MHz
# DMC 地板的作用：消除 DRAM 延迟尖峰造成的帧节奏卡顿（在 RG353V 上实测有效）；
# 写失败就静默跳过，不影响 CPU 档位设置。
MODE="${1:-balance}"
case "$MODE" in
    perf)  MAX=1992000; GOV=performance; DMC=780000000 ;;
    *)     MAX=1800000; GOV=schedutil;   DMC=auto      ;;
esac

for c in 0 1 2 3; do
    echo "$MAX" > /sys/devices/system/cpu/cpu$c/cpufreq/scaling_max_freq 2>/dev/null
    echo "$GOV" > /sys/devices/system/cpu/cpu$c/cpufreq/scaling_governor 2>/dev/null
done

# DMC / DRAM 频率
DMC_DIR=/sys/class/devfreq/dmc
if [ -d "$DMC_DIR" ]; then
    if [ "$DMC" = "auto" ]; then
        LOW=$(cat "$DMC_DIR/available_frequencies" 2>/dev/null | awk '{print $1}')
        [ -n "$LOW" ] && echo "$LOW" > "$DMC_DIR/min_freq" 2>/dev/null
    else
        echo "$DMC" > "$DMC_DIR/min_freq" 2>/dev/null
    fi
fi

echo "mode=$MODE max=$MAX governor=$GOV dmc=$DMC"
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq
cat "$DMC_DIR/min_freq" 2>/dev/null
