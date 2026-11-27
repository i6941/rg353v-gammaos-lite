#!/usr/bin/env bash
# 用途：按顶层目录增量拉取 GammaOSNextDistribution-14（27 GB）。git 单包直传会卡死，
#       这里用 tree:0 部分克隆 + sparse-checkout add 逐目录抓取，每个目录可单独重试。
# 用法：bash scripts/fetch_tree_incremental.sh [目标目录]
# 说明：中断后重跑同一脚本即可续传（已抓取的目录会跳过检查）。
set -uo pipefail
DEST="${1:-$HOME/aosp/gammaos14}"
REPO=https://github.com/TheGammaSqueeze/GammaOSNextDistribution-14.git
BRANCH=develop
PORT="${PROXY_PORT:-7890}"
GW="$(ip route show default | awk '{print $3}')"
export http_proxy="http://$GW:$PORT" https_proxy="http://$GW:$PORT"

# 需要参与编译的目录（跳过 cts/pdk/sdk/test/developers 等仅供 CTS 的目录）
DIRS=(build art bionic bootable dalvik device external frameworks hardware kernel \
      libcore libnativehelper lineage-sdk lineage lineage_build_unified \
      lineage_patches_unified packages prebuilts system tools vendor gammaos)

if [ ! -d "$DEST/.git" ]; then
    echo "=== init+fetch commit $(date -Iseconds) ==="
    rm -rf "$DEST"; mkdir -p "$DEST"; cd "$DEST" || exit 1
    git init -q
    git remote add origin "$REPO"
    for i in 1 2 3 4 5; do
        if git fetch --depth 1 --filter=tree:0 origin "$BRANCH"; then break; fi
        echo "fetch commit failed (attempt $i), retry"; sleep 20
    done
    git sparse-checkout init --no-cone
    git sparse-checkout set '.gitattributes' '.gitignore' 'Android.bp' 'BUILD' 'LICENSE' 'WORKSPACE' 'build.sh' 'bootstrap.bash' 'gen_ota_package.sh' 'update-gapps.sh' 'lk_inc.mk'
fi
cd "$DEST" || exit 1

for d in "${DIRS[@]}"; do
    if [ -e "$d" ] && [ -n "$(ls -A "$d" 2>/dev/null)" ]; then
        echo "skip $d (already present)"
        continue
    fi
    ok=0
    for i in 1 2 3; do
        echo "=== add $d attempt $i $(date -Iseconds) ==="
        if git sparse-checkout add "$d"; then ok=1; break; fi
        sleep 15
    done
    if [ $ok -ne 1 ]; then echo "FAILED $d"; fi
    du -sh "$DEST" | awk -v d="$d" '{print "size_after_" d "=" $1}'
done
echo "=== DONE $(date -Iseconds) ==="
git -C "$DEST" checkout -q "$BRANCH" 2>/dev/null || true
du -sh "$DEST"
