#!/system/bin/sh
# GammaOS Next Lite 首次开机：精简包 + 关闭动画/无线 + IO/内存策略
# 幂等：重复开机执行无害；结果写入 /data/local/tmp/lite-trim.log
LOG=/data/local/tmp/lite-trim.log
PKGS="com.android.launcher3 com.android.bips com.android.dreams.phototable com.android.stk org.lineageos.recorder com.android.printspooler org.lineageos.updater"

echo "lite-trim start $(date)" >> "$LOG"

# 1) 动画全部关闭
settings put global window_animation_scale 0
settings put global transition_animation_scale 0
settings put global animator_duration_scale 0

# 2) 无线默认关闭
svc wifi disable
svc bluetooth disable

# 3) IO / 内存策略（RK3566 游戏机场景）
#    SD 卡预读 128 -> 1024 KB，加快 ROM 加载
echo 1024 > /sys/block/mmcblk0/queue/read_ahead_kb 2>>"$LOG"
#    降低 swappiness，避免把匿名页换到 SD 卡上（慢且伤卡），优先用 zram
echo 20 > /proc/sys/vm/swappiness 2>>"$LOG"

# 4) 禁用本机用不上的预置包
for p in $PKGS; do
    out=$(pm disable-user --user 0 "$p" 2>&1)
    echo "$p -> $out" >> "$LOG"
done

# 5) 电源档：默认 balance（schedutil + 1800MHz），需要时用 perf-mode.sh perf 切超频档
if [ -x /system/bin/perf-mode.sh ] || [ -f /system/bin/perf-mode.sh ]; then
    sh /system/bin/perf-mode.sh balance >> "$LOG" 2>&1
fi

# 6) RetroArch 调优（只做一次，用标记文件守卫，之后尊重用户自己的改动）
MARK=/data/local/tmp/.ra-tuned
COREDIR=/data/data/com.retroarch.aarch64/cores
SRC=/system/etc/retroarch-cores
RACFG=/storage/emulated/0/RetroArch/config

#    镜像里自带 retroarch.tar.zst（预置应用数据），首次开机由系统解包；
#    这里最多等 120 秒，避免在解包完成前抢先安装导致目录不存在。
i=0
while [ ! -d "$COREDIR" ] && [ "$i" -lt 60 ]; do
    sleep 2
    i=$((i + 1))
done

if [ ! -f "$MARK" ] && [ -d "$COREDIR" ] && [ -f "$SRC/parallel_n64_libretro_android.so" ]; then
    # 6.1 安装 ParaLLEl N64 核心（Rice 渲染，HLE RSP：实测比 GLideN64 快约 10 帧）
    if [ ! -f "$COREDIR/parallel_n64_libretro_android.so" ]; then
        cp -f "$SRC/parallel_n64_libretro_android.so" "$COREDIR/parallel_n64_libretro_android.so"
        chown 10142:10142 "$COREDIR/parallel_n64_libretro_android.so"
        chmod 600 "$COREDIR/parallel_n64_libretro_android.so"
        echo "installed parallel_n64 core" >> "$LOG"
    fi

    # 6.2 nano 的 N64 启动项写死 mupen64plus_next_gles3，用它顶替（原核心留一份备份）
    if [ ! -f "$COREDIR/mupen64plus_next_gles3_libretro_android.so.orig" ]; then
        cp -f "$COREDIR/mupen64plus_next_gles3_libretro_android.so" \
              "$COREDIR/mupen64plus_next_gles3_libretro_android.so.orig" 2>>"$LOG"
    fi
    cp -f "$COREDIR/parallel_n64_libretro_android.so" "$COREDIR/mupen64plus_next_gles3_libretro_android.so"
    chown 10142:10142 "$COREDIR/mupen64plus_next_gles3_libretro_android.so"
    chmod 600 "$COREDIR/mupen64plus_next_gles3_libretro_android.so"

    # 6.3 ParaLLEl N64：Rice 插件 + HLE RSP
    P64="$RACFG/ParaLLEl N64/ParaLLEl N64.opt"
    mkdir -p "$RACFG/ParaLLEl N64" 2>/dev/null
    if [ -f "$P64" ]; then
        sed -i 's/^parallel-n64-gfxplugin = .*/parallel-n64-gfxplugin = "rice"/' "$P64"
        sed -i 's/^parallel-n64-rspplugin = .*/parallel-n64-rspplugin = "hle"/' "$P64"
    else
        printf 'parallel-n64-gfxplugin = "rice"\nparallel-n64-rspplugin = "hle"\n' > "$P64"
    fi
    chown 10142:1078 "$P64" 2>/dev/null
    chmod 660 "$P64" 2>/dev/null

    # 6.4 PCSX-ReARMed：开启增强分辨率（PSX 2x）
    PSX="$RACFG/PCSX-ReARMed/PCSX-ReARMed.opt"
    mkdir -p "$RACFG/PCSX-ReARMed" 2>/dev/null
    if [ -f "$PSX" ]; then
        sed -i 's/^pcsx_rearmed_neon_enhancement_enable = .*/pcsx_rearmed_neon_enhancement_enable = "enabled"/' "$PSX"
        sed -i 's/^pcsx_rearmed_neon_enhancement_no_main = .*/pcsx_rearmed_neon_enhancement_no_main = "enabled"/' "$PSX"
    else
        printf 'pcsx_rearmed_neon_enhancement_enable = "enabled"\npcsx_rearmed_neon_enhancement_no_main = "enabled"\n' > "$PSX"
    fi
    chown 10142:1078 "$PSX" 2>/dev/null
    chmod 660 "$PSX" 2>/dev/null

    echo "retroarch tuning applied $(date)" >> "$LOG"
    touch "$MARK"
fi

echo "lite-trim done $(date)" >> "$LOG"
