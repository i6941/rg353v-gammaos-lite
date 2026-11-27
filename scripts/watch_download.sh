#!/usr/bin/env bash
# 看门狗：等当前 curl 结束后校验 tar 包；不完整则从头重下（codeload 不支持续传）。
# 结束时会打印明确标记，宿主侧据此唤醒 agent。
# 用法：bash scripts/watch_download.sh [tar 路径] [最大尝试次数]
set -uo pipefail

TAR="${1:-/home/aosp/gammaos14.tar.gz}"
MAXTRY="${2:-3}"
URL="https://codeload.github.com/TheGammaSqueeze/GammaOSNextDistribution-14/tar.gz/refs/heads/develop"
LOG="/home/aosp/dl.log"

echo "[watch] 开始监控 $(date '+%F %T') 目标=$TAR"

check() {
  if [ ! -f "$TAR" ]; then echo "[watch] 文件不存在"; return 1; fi
  local size; size=$(stat -c %s "$TAR")
  echo "[watch] 大小 $size 字节，开始 gzip 校验（可能几分钟）"
  if gzip -t "$TAR" 2>/dev/null; then
    echo "[watch] gzip 校验通过"
    return 0
  fi
  echo "[watch] gzip 校验失败（截断或损坏）"
  return 1
}

for attempt in $(seq 1 "$MAXTRY"); do
  # 用「文件大小连续 2 次不再增长」判断下载结束，避免 pgrep 误匹配别的进程
  prev=-1; stable=0
  while true; do
    cur=$(stat -c %s "$TAR" 2>/dev/null || echo 0)
    if [ "$cur" -eq "$prev" ]; then stable=$((stable+1)); else stable=0; fi
    prev=$cur
    [ "$stable" -ge 2 ] && break
    sleep 60
  done
  sleep 5

  if check; then
    echo "[watch] DOWNLOAD_OK size=$(stat -c %s "$TAR") attempts=$attempt"
    exit 0
  fi

  if [ "$attempt" -lt "$MAXTRY" ]; then
    echo "[watch] 第 $attempt 次不完整，从头重下 $(date '+%F %T')"
    rm -f "$TAR"
    ( nohup curl -L --retry 10 --retry-delay 5 -o "$TAR" "$URL" > "$LOG" 2>&1 & )
    sleep 60
  fi
done

echo "[watch] DOWNLOAD_FAILED $(date '+%F %T')"
exit 1
