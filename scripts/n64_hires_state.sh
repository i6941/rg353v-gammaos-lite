#!/system/bin/sh
# RG353V · N64 高清纹理状态的只读体检脚本（在设备上运行）
#
# 用法：
#   adb push scripts/n64_hires_state.sh /data/local/tmp/
#   adb shell sh /data/local/tmp/n64_hires_state.sh
#
# 输出四块：核心与选项文件、两套核心的纹理相关开关、纹理包与缓存目录、最近日志里的 hires 行。

RA=/storage/emulated/0/RetroArch
OPT_PARA="$RA/config/ParaLLEl N64/ParaLLEl N64.opt"
OPT_MUPEN="$RA/config/Mupen64Plus-Next/Mupen64Plus-Next.opt"
LOG=/storage/emulated/0/Android/data/com.retroarch.aarch64/files/logs/retroarch.log

echo "===== 1) 核心文件 ====="
ls -l /data/user/0/com.retroarch.aarch64/cores/*n64*.so /data/user/0/com.retroarch.aarch64/cores/mupen64plus_next*.so 2>/dev/null

echo
echo "===== 2) 两套核心的纹理开关 ====="
echo "--- ParaLLEl N64 ($OPT_PARA)"
grep -E '^(parallel-n64-gfxplugin|parallel-n64-gliden64-(txHiresEnable|txHiresFullAlphaChannel|CorrectTexrectCoords|txCacheCompression))' "$OPT_PARA" 2>/dev/null
echo "--- Mupen64Plus-Next ($OPT_MUPEN)"
grep -E '^(mupen64plus-(rdp-plugin|txHiresEnable|txHiresFullAlphaChannel|EnableEnhancedHighResStorage|EnableEnhancedTextureStorage|CorrectTexrectCoords|txCacheCompression))' "$OPT_MUPEN" 2>/dev/null

echo
echo "===== 3) 纹理包与缓存目录 ====="
echo "--- hires_texture 顶层"
ls -l "$RA/system/hires_texture/" 2>/dev/null
for d in "$RA/system/hires_texture"/*/; do
  [ -d "$d" ] || continue
  echo "  $(basename "$d"): $(find "$d" -type f 2>/dev/null | wc -l) 个文件, $(du -sh "$d" 2>/dev/null | cut -f1)"
done
echo "--- 可能的缓存目录"
for c in "$RA/system/Mupen64plus/cache" "$RA/system/ParallelN64/cache" "$RA/system/cache" "$RA/cache"; do
  [ -d "$c" ] && echo "  $c: $(ls -l "$c" 2>/dev/null | grep -c hts) 个 hts, $(du -sh "$c" 2>/dev/null | cut -f1)"
done
echo "--- 全盘 .hts 位置"
find /storage/emulated/0 -maxdepth 6 -name '*.hts' 2>/dev/null | head -10

echo
echo "===== 4) 最近日志里的核心与 hires ====="
if [ -f "$LOG" ]; then
  grep -aE 'Loading dynamic libretro core|Core-specific overrides|Goodname|hires|LoadHiRes|GLideN64' "$LOG" | tail -12
else
  echo "  (没有日志：$LOG)"
fi

echo
echo "===== 5) nano 的 N64 配置位置 ====="
grep -ra -l 'n64' /system/etc/gammaos-nano/ /system/etc/nano_xmb/ 2>/dev/null | head -5

echo
echo "===== 6) 核心二进制的选项键前缀（决定 .opt 该写哪套键）====="
for so in /data/user/0/com.retroarch.aarch64/cores/parallel_n64_libretro_android.so \
          /data/user/0/com.retroarch.aarch64/cores/mupen64plus_next_gles3_libretro_android.so; do
  [ -f "$so" ] || continue
  echo "--- $(basename "$so")"
  echo "  md5: $(md5sum "$so" | cut -d' ' -f1)"
  echo "  parallel-n64 键数: $(strings "$so" 2>/dev/null | grep -o 'parallel-n64-[A-Za-z0-9-]*' | sort -u | wc -l)"
  echo "  mupen64plus 键数: $(strings "$so" 2>/dev/null | grep -o 'mupen64plus-[A-Za-z0-9-]*' | sort -u | wc -l)"
  echo "  GLideN64 字样: $(strings "$so" 2>/dev/null | grep -c 'GLideN64')"
  strings "$so" 2>/dev/null | grep -oE '[A-Za-z0-9-]*txHiresEnable' | sort -u | sed 's/^/  hires键: /'
done

