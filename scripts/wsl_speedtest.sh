#!/usr/bin/env bash
# 用途：在 WSL 内探测代理带宽（下载 30 MB 的 python-build-standalone）。
# 用法：bash scripts/wsl_speedtest.sh [端口，默认 7890]
set -uo pipefail
port="${1:-7890}"
gw="$(ip route show default | awk '{print $3}')"
url='https://github.com/astral-sh/python-build-standalone/releases/download/20250918/cpython-3.11.13%2B20250918-x86_64-unknown-linux-gnu-install_only.tar.gz'
echo "proxy=$gw:$port"
timeout 90 curl -sL -x "http://$gw:$port" -o /tmp/speedtest.tgz -w 'proxy speed=%{speed_download} B/s size=%{size_download} code=%{http_code}\n' "$url" || echo "proxy download interrupted"
ls -l /tmp/speedtest.tgz 2>/dev/null | awk '{print "bytes="$5}'
