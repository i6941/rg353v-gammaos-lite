#!/usr/bin/env bash
# 用途：完整克隆 GammaOSNextDistribution-14（A14/LOS21 GSI 源码，depth=1 单分支）。
#       默认直连 GitHub（不走代理）；需要代理时显式设置环境变量：
#         USE_PROXY=1 PROXY_PORT=7890 bash scripts/fetch_sources.sh
#       失败自动重试；成功后会打印文件数和体积。
# 用法：bash scripts/fetch_sources.sh [目标目录]
set -uo pipefail
DEST="${1:-$HOME/aosp/gammaos14}"
REPO=https://github.com/TheGammaSqueeze/GammaOSNextDistribution-14.git
BRANCH="${BRANCH:-develop}"
PORT="${PROXY_PORT:-7890}"
GW="$(ip route show default | awk '{print $3}')"

unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY || true
if [ "${USE_PROXY:-0}" = "1" ] && [ -n "$GW" ]; then
    export http_proxy="http://$GW:$PORT" https_proxy="http://$GW:$PORT"
    echo "using proxy $http_proxy"
fi

mkdir -p "$(dirname "$DEST")"
for i in 1 2 3 4 5; do
    echo "=== attempt $i $(date -Iseconds) ==="
    rm -rf "$DEST"
    if git -c http.postBuffer=1048576000 -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=30 \
        clone --depth 1 --single-branch -b "$BRANCH" "$REPO" "$DEST" \
        && [ -d "$DEST/build" ] && [ -d "$DEST/frameworks" ]; then
        echo "CLONE_OK size=$(du -sh "$DEST" | cut -f1) files=$(find "$DEST" -type f | wc -l)"
        exit 0
    fi
    echo "attempt $i failed or incomplete, retry in 60s"
    sleep 60
done
echo CLONE_FAILED
exit 1
