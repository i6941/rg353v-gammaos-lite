#!/usr/bin/env bash
# 把大文件切成 <2GB 的分片（用于 GitHub Release），并生成校验与重组说明。
# 用法：bash scripts/split-assets.sh <文件> [输出目录] [单片大小]
set -uo pipefail

SRC="${1:?用法: split-assets.sh <file> [outdir] [chunk]}"
OUT="${2:-$(dirname "$SRC")/release-parts}"
CHUNK="${3:-1500M}"

mkdir -p "$OUT"
BASE=$(basename "$SRC")
rm -f "$OUT/$BASE".part*

split -b "$CHUNK" -d -a 3 "$SRC" "$OUT/$BASE.part"

cd "$OUT"
sha256sum "$BASE".part* > SHA256SUMS.parts
BFILE=$(basename "$SRC")
cat > "join-${BFILE}.bat" <<EOF
@echo off
rem 把这些分片合并回原文件：双击运行，或在 cmd 里执行
copy /b ${BFILE}.part000+${BFILE}.part001+${BFILE}.part002 ${BFILE}
echo 合并完成，请用 SHA256SUMS.parts 校验
pause
EOF

cat > "join-${BFILE}.sh" <<EOF
#!/usr/bin/env bash
cat ${BFILE}.part* > ${BFILE}
sha256sum -c SHA256SUMS.parts
EOF
chmod +x "join-${BFILE}.sh"

echo "分片完成：$OUT"
ls -l .
