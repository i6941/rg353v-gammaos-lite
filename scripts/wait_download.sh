#!/usr/bin/env bash
# 等待下载结束（按文件大小连续两次不增长判断），然后校验 gzip，不重启下载。
# 与 watch_download.sh 的区别：只观察，不干预，用于已有 curl 正在跑的场景。
# 用法：bash scripts/wait_download.sh [tar 路径]
set -uo pipefail

TAR="${1:-/home/aosp/gammaos14.tar.gz}"
prev=-1
stable=0

while [ "$stable" -lt 2 ]; do
  cur=$(stat -c %s "$TAR" 2>/dev/null || echo 0)
  if [ "$cur" = "$prev" ]; then
    stable=$((stable + 1))
  else
    stable=0
  fi
  prev=$cur
  sleep 60
done

echo "DOWNLOAD_STOPPED size=$prev"
if gzip -t "$TAR"; then
  echo GZIP_OK
  exit 0
else
  echo GZIP_FAIL
  exit 1
fi
