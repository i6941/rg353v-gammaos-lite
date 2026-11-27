#!/system/bin/sh
# GammaOS Next Lite：把 SD 卡上的 ROM 目录接到 nano 的 ROM 目录
# 关键：卡是由 vold 挂载到 /mnt/media_rw/<uuid> 的（热插拔后才会出现），
#       所以这里等的是 vold 的挂载点，而不是 /dev/block/mmcblk1（那个节点在本机上不出现）
LOG=/data/local/tmp/cardroms.log
CFG=/data/system/nano_systems.json
TPL=/system/etc/nano-cardroms/nano_systems.json

echo "cardroms start $(date)" >> "$LOG"

# 1) 等 vold 挂载外部卷（最多 90 秒）
i=0
BASE=""
while [ $i -lt 90 ]; do
    for d in /mnt/media_rw/*; do
        [ -d "$d/famicom" ] && BASE="$d" && break
    done
    [ -n "$BASE" ] && break
    sleep 1
    i=$((i + 1))
done
if [ -z "$BASE" ]; then
    echo "no sd volume after wait" >> "$LOG"
    exit 0
fi
echo "volume=$BASE" >> "$LOG"

# 2) 按目录映射 bind 到 nano 的 ROM 目录
for pair in nes:famicom snes:sfc gba:gba genesis:megadrive n64:n64 psx:psx; do
    id=${pair%%:*}
    src=${pair##*:}
    [ -d "$BASE/$src" ] || continue
    mkdir -p "/data/media/0/ROMs/$id"
    grep -q " /data/media/0/ROMs/$id " /proc/mounts || \
        mount --bind "$BASE/$src" "/data/media/0/ROMs/$id" 2>>"$LOG"
    echo "bind $src -> $id" >> "$LOG"
done

# 3) 清掉 ROM 缓存，强制 nano 启动后全量重扫（缓存会自动重建）
rm -f /data/system/nano_xmb_cache/*.list 2>>"$LOG"

# 4) 扩展名白名单（默认只认各系统原始后缀，中文 ROM 多为 .zip/.chd/.pbp）
if [ -f "$TPL" ]; then
    if [ ! -f "$CFG" ] || ! grep -q '".zip"' "$CFG"; then
        cp -f "$TPL" "$CFG"
        chown root:root "$CFG"
        chmod 644 "$CFG"
        echo "nano_systems.json updated from template" >> "$LOG"
    fi
fi

# 4) 让 nano 重新扫描（若 nano 未在运行，这一句无副作用）
setprop ctl.restart gammaos-nano 2>>"$LOG"
echo "cardroms done $(date)" >> "$LOG"
