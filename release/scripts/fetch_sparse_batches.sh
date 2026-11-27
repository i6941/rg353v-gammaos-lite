#!/usr/bin/env bash
# 分块拉取单仓大树的文件内容（配合 --filter=blob:none 的克隆）。
# 背景：codeload tar 包在 5–7 GB 处反复截断且不支持 Range；本方案每次只签出若干顶层目录，
#       git 只按需取这些路径的 blob，单块失败可单独重试，不会整车重来。
#
# 用法：bash scripts/fetch_sparse_batches.sh <仓库目录> [分支]
set -uo pipefail

# WSL 默认 1024 个文件句柄，大规模 checkout + LFS 会报 "too many open files"
ulimit -n 65536 2>/dev/null || true

REPO="${1:?用法: fetch_sparse_batches.sh <repo dir> [branch]}"
REF="${2:-develop}"
LOG="/home/aosp/sparse.log"

# 已完成：build art bionic bootable cts dalvik developers development device
#          frameworks libcore libnativehelper system hardware kernel
#          external packages
# 剩余批次（prebuilts 拆细，避免单批过大在断线时全废）
BATCHES=(
  "prebuilts/clang prebuilts/clang-tools"
  "prebuilts/gcc prebuilts/kernel-build-tools"
  "prebuilts/sdk prebuilts/ndk prebuilts/vndk"
  "prebuilts/build-tools prebuilts/misc prebuilts/runtime"
  "prebuilts/jdk prebuilts/go prebuilts/rust"
  "prebuilts/abi-dumps prebuilts/android-emulator prebuilts/asuite prebuilts/bazel prebuilts/bundletool prebuilts/checkcolor prebuilts/checkstyle prebuilts/cmdline-tools prebuilts/devtools prebuilts/extract-tools prebuilts/gradle-plugin prebuilts/ktlint prebuilts/manifest-merger prebuilts/maven_repo prebuilts/module_sdk prebuilts/qemu-kernel prebuilts/r8 prebuilts/remoteexecution-client prebuilts/tools prebuilts/tools-lineage"
  "android gammaos lineage lineage-sdk lineage_build_unified lineage_patches_unified pdk platform_testing test treble_app trusty vendor"
)

cd "$REPO" || exit 1
echo "[sparse] start $(date '+%F %T') repo=$REPO ref=$REF" | tee -a "$LOG"

for batch in "${BATCHES[@]}"; do
  echo "[sparse] 批次: $batch  $(date '+%T')" | tee -a "$LOG"
  ok=0
  for attempt in 1 2 3; do
    # add 是追加（set 会重置并删掉已签出的文件，不能用）
    if git sparse-checkout add $batch >>"$LOG" 2>&1 && git checkout "$REF" >>"$LOG" 2>&1; then
      ok=1
      break
    fi
    echo "[sparse] 批次失败，第 $attempt 次，30 秒后重试: $batch" | tee -a "$LOG"
    sleep 30
  done
  if [ "$ok" -eq 1 ]; then
    echo "[sparse] OK  $(du -sh "$REPO" | cut -f1)  $(date '+%T')" | tee -a "$LOG"
  else
    echo "[sparse] FAIL 批次: $batch" | tee -a "$LOG"
  fi
done

echo "[sparse] done $(date '+%F %T')" | tee -a "$LOG"
echo "SPARSE_DONE"
