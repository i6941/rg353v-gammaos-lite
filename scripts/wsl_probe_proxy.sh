#!/usr/bin/env bash
# 用途：探测 WSL 到 Windows 宿主的代理连通性并测速（Clash 默认 7890）。
# 用法：bash scripts/wsl_probe_proxy.sh [端口，默认 7890]
set -uo pipefail
port="${1:-7890}"
gw="$(ip route show default | awk '{print $3}')"
echo "default_gateway=$gw port=$port"
if [ -z "$gw" ]; then echo "no default gw"; exit 1; fi
if timeout 15 curl -s -x "http://$gw:$port" -o /dev/null -w 'probe_code=%{http_code}\n' https://github.com/; then
    echo "proxy reachable, speed test:"
    timeout 40 curl -sL -x "http://$gw:$port" -o /dev/null -w 'speed=%{speed_download} B/s size=%{size_download}\n' \
        https://github.com/TheGammaSqueeze/rk-android14/archive/refs/heads/main.tar.gz || true
else
    echo "proxy NOT reachable at $gw:$port"
fi
echo "direct speed test:"
timeout 40 curl -sL -o /dev/null -w 'speed=%{speed_download} B/s size=%{size_download}\n' \
    https://github.com/TheGammaSqueeze/rk-android14/archive/refs/heads/main.tar.gz || true
