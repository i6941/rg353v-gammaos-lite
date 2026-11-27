#!/usr/bin/env bash
# 用途：对已完成的 partial clone（tree:0/blob:none）按顶层目录逐个 checkout，
#       拉取所需 blob。**不走代理**（用户要求节省代理流量），每个目录多轮重试。
# 用法：bash scripts/fetch_checkout_dirs.sh [仓库目录]
# 说明：中断后重跑即可续传；已 checkout 的目录会跳过。
set -uo pipefail
REPO_DIR="${1:-$HOME/aosp/gammaos14}"
unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY || true
cd "$REPO_DIR" || exit 1

# 结束上一轮残留的 git 子进程（按 /proc 扫，避免 pkill 匹配到自身命令行）
for p in /proc/[0-9]*; do
    cmd=$(tr '\0' ' ' < "$p/cmdline" 2>/dev/null) || continue
    case "$cmd" in
        *"git checkout"*|*"git-remote-https"*|*"git fetch"*)
            kill -9 "${p#/proc/}" 2>/dev/null || true ;;
    esac
done

DIRS=(build art bionic bootable dalvik device external frameworks hardware kernel \
      libcore libnativehelper lineage-sdk lineage lineage_build_unified \
      lineage_patches_unified packages prebuilts system tools vendor gammaos)

for d in "${DIRS[@]}"; do
    if [ -d "$d" ] && [ -n "$(ls -A "$d" 2>/dev/null)" ]; then
        echo "skip $d"
        continue
    fi
    ok=0
    for i in 1 2 3 4; do
        echo "=== checkout $d attempt $i $(date -Iseconds) ==="
        if git checkout develop -- "$d" >/dev/null 2>"$REPO_DIR/.checkout.err.$d"; then
            ok=1; break
        fi
        tail -2 "$REPO_DIR/.checkout.err.$d"
        sleep 10
    done
    [ $ok -eq 1 ] || echo "FAILED $d"
    echo "size=$(du -sh "$REPO_DIR" | cut -f1) dir=$d"
done
echo "=== DONE $(date -Iseconds) size=$(du -sh "$REPO_DIR" | cut -f1) ==="
