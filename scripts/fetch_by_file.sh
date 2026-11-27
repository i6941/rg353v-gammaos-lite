#!/usr/bin/env bash
# 按文件下载 GitHub 仓库工作树（raw.githubusercontent 支持 Range，可续传、可并行）。
# 用于 codeload tar 包反复在 5–7 GB 处截断、且不支持续传的场景。
#
# 用法：bash scripts/fetch_by_file.sh <files.txt> <目标目录> <commit> [并行度] [owner/repo]
# files.txt 由：git -C <blobless-clone> ls-tree -r -l --full-tree HEAD > files.txt 生成
#
# 特性：
#   - 已存在且大小一致的文件直接跳过（可反复重跑续传）
#   - 每个文件下到 .part，大小核对通过才改名
#   - 失败记录到 <目标目录>/../fetch-failures.txt，重跑即可补齐
set -uo pipefail

LIST="${1:?用法: fetch_by_file.sh <files.txt> <dest> <commit> [并行] [owner/repo]}"
DEST="${2:?}"
COMMIT="${3:?}"
PAR="${4:-8}"
REPO="${5:-TheGammaSqueeze/GammaOSNextDistribution-14}"
BASE="https://raw.githubusercontent.com/${REPO}/${COMMIT}"
FAILLOG="$(dirname "$DEST")/fetch-failures.txt"

mkdir -p "$DEST"
: > "$FAILLOG"

fetch_one() {
  local meta="$1" path="$2" mode type sha size target cur url tmp actual
  IFS=' ' read -r mode type sha size <<< "$meta"
  [ "$type" = "blob" ] || return 0
  target="$DEST/$path"
  if [ -f "$target" ] && [ "$(stat -c %s "$target")" = "$size" ]; then
    return 0
  fi
  mkdir -p "$(dirname "$target")"
  url="$BASE/$path"
  tmp="$target.part"
  if curl -L --fail -sS --retry 3 --retry-delay 2 --connect-timeout 20 -o "$tmp" "$url"; then
    actual=$(stat -c %s "$tmp")
    if [ "$actual" = "$size" ]; then
      mv -f "$tmp" "$target"
    else
      echo "SIZE $path expected=$size got=$actual" >> "$FAILLOG"
      rm -f "$tmp"
    fi
  else
    echo "FAIL $path" >> "$FAILLOG"
    rm -f "$tmp"
  fi
}
export -f fetch_one
export DEST BASE FAILLOG

echo "列表: $LIST"
echo "目标: $DEST"
echo "并行: $PAR  仓库: $REPO  提交: $COMMIT"

# 逐行喂给并行 worker（路径里有空格也安全：作为位置参数传递）
awk -F'\t' 'NF>=2 {printf "%s\t%s\n", $1, $2}' "$LIST" |
  xargs -d '\n' -P "$PAR" -n 1 -I LINE bash -c 'meta="${LINE%%	*}"; path="${LINE#*	}"; fetch_one "$meta" "$path"'

total=$(grep -c . "$FAILLOG" 2>/dev/null || echo 0)
echo "失败条目: $total"
[ "$total" -eq 0 ] && echo FETCH_OK || { echo FETCH_INCOMPLETE; head -5 "$FAILLOG"; }
