#!/system/bin/sh
# 两种电源档：balance（schedutil + 1800MHz）/ perf（performance + 1992MHz）
MODE="${1:-balance}"
case "$MODE" in
    perf)  MAX=1992000; GOV=performance ;;
    *)     MAX=1800000; GOV=schedutil  ;;
esac
for c in 0 1 2 3; do
    echo "$MAX" > /sys/devices/system/cpu/cpu$c/cpufreq/scaling_max_freq 2>/dev/null
    echo "$GOV" > /sys/devices/system/cpu/cpu$c/cpufreq/scaling_governor 2>/dev/null
done
echo "mode=$MODE max=$MAX governor=$GOV"
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq
