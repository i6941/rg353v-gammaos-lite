#!/usr/bin/env bash
# 用途：测量 WSL（构建环境实际所在）到 GitHub / Google 的下载速度，直连与宿主代理各测一次。
# 用法：bash scripts/wsl_net_probe.sh [代理端口，默认 7890]
set -uo pipefail
port="${1:-7890}"
gw="$(ip route show default | awk '{print $3}')"
proxy="http://$gw:$port"

urls=(
  "https://codeload.github.com/TheGammaSqueeze/rk-android14/tar.gz/refs/heads/main|github"
  "https://dl.google.com/dl/android/maven2/com/android/tools/build/gradle/8.5.0/gradle-8.5.0.jar|google"
)

probe() {
  local label="$1" url="$2" px="$3"
  local args=(-sL --max-time 25 -o /dev/null -w 'speed=%{speed_download}B/s size=%{size_download} connect=%{time_connect}s tls=%{time_appconnect}s code=%{http_code}')
  if [ -n "$px" ]; then args=(-x "$px" "${args[@]}"); fi
  printf '%-28s %-10s ' "$label" "${px:+proxy}${px:-direct}"
  curl "${args[@]}" "$url" || echo "FAILED"
  echo
}

echo "wsl gateway=$gw proxy=$proxy"
for item in "${urls[@]}"; do
  url="${item%%|*}"; label="${item##*|}"
  probe "$label" "$url" ""
  probe "$label" "$url" "$proxy"
done
