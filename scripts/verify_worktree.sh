#!/usr/bin/env bash
# 校验 sparse-checkout 出来的工作树是否完整（顶层条目是否都在、git status 是否干净）。
# 用法：bash scripts/verify_worktree.sh <仓库目录>
set -uo pipefail

REPO="${1:?用法: verify_worktree.sh <repo dir>}"
cd "$REPO" || exit 1

total=0
missing=0
while IFS= read -r entry; do
  total=$((total + 1))
  if [ ! -e "$entry" ] && [ ! -L "$entry" ]; then
    echo "MISSING  $entry"
    missing=$((missing + 1))
  fi
done < <(git ls-tree --name-only HEAD)

echo "----"
echo "顶层条目总数: $total"
echo "缺失条目数:   $missing"
echo "sparse 目录数: $(git sparse-checkout list | wc -l)"
echo "git status 行数: $(git status --short 2>/dev/null | wc -l)"
echo "HEAD: $(git rev-parse --short HEAD)"

[ "$missing" -eq 0 ] && echo "WORKTREE_COMPLETE" || echo "WORKTREE_INCOMPLETE"
