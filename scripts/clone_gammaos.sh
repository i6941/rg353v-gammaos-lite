#!/usr/bin/env bash
# 用途：克隆 GammaOSNextDistribution-14（27 GB）并带重试。
# 由于单包太大，先做 blob:none 的 partial clone（只取提交和目录树），checkout 时按需拉 blobs。
# 用法：bash scripts/clone_gammaos.sh [目标目录，默认 ~/aosp/gammaos14]
set -uo pipefail
DEST="${1:-$HOME/aosp/gammaos14}"
REPO=https://github.com/TheGammaSqueeze/GammaOSNextDistribution-14.git
mkdir -p "$(dirname "$DEST")"
for i in 1 2 3 4 5; do
    echo "=== attempt $i $(date -Iseconds) ==="
    rm -rf "$DEST"
    if git clone --depth 1 --filter=blob:none --single-branch -b develop "$REPO" "$DEST"; then
        echo "FILTER_CLONE_OK"
        break
    fi
    echo "attempt $i failed, retrying in 30s"
    sleep 30
done
if [ ! -d "$DEST/.git" ]; then echo CLONE_FAILED; exit 1; fi
echo "=== checkout (lazy blob fetch) $(date -Iseconds) ==="
cd "$DEST" || exit 1
git checkout develop || { echo CHECKOUT_FAILED; exit 1; }
echo "CHECKOUT_OK $(du -sh "$DEST" | cut -f1)"
