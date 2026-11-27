#!/system/bin/sh
# GammaOS Next Lite 首次开机：精简包 + 关闭动画 + 关闭无线默认
# 幂等：重复开机执行无害；结果写入 /data/local/tmp/lite-trim.log
LOG=/data/local/tmp/lite-trim.log
PKGS="com.android.launcher3 com.android.bips com.android.dreams.phototable com.android.stk org.lineageos.recorder com.android.printspooler org.lineageos.updater"

echo "lite-trim start $(date)" >> "$LOG"

# 1) 动画全部关闭：XMB 切换更跟手，减少 GPU 合成开销
settings put global window_animation_scale 0
settings put global transition_animation_scale 0
settings put global animator_duration_scale 0

# 2) 无线默认关闭（游戏机不需要常开，省电也少几个常驻服务）
svc wifi disable
svc bluetooth disable

# 3) 禁用本机用不上的预置包
for p in $PKGS; do
    out=$(pm disable-user --user 0 "$p" 2>&1)
    echo "$p -> $out" >> "$LOG"
done

echo "lite-trim done $(date)" >> "$LOG"
