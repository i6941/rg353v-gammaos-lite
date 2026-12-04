#!/system/bin/sh
# 查看 ROM 库存：每个系统的文件数与前几个名字，以及可能存在游戏的其它位置。
# 用法：adb push scripts/rom_inventory.sh /data/local/tmp/ && adb shell sh /data/local/tmp/rom_inventory.sh
ROM=/storage/emulated/0/ROMs
CARD=/storage/00000000-0000-0000-0000-000000000003

echo "===== /sdcard/ROMs 各系统文件数 ====="
for d in "$ROM"/*/; do
  [ -d "$d" ] || continue
  n=$(find "$d" -maxdepth 1 -type f 2>/dev/null | wc -l)
  echo "  $(basename "$d"): $n"
done

echo
echo "===== 卡上原始目录各系统文件数 ====="
for d in "$CARD"/*/; do
  [ -d "$d" ] || continue
  n=$(find "$d" -maxdepth 1 -type f 2>/dev/null | wc -l)
  echo "  $(basename "$d"): $n"
done

echo
echo "===== PSP 目录内容 ====="
ls -1 "$ROM/psp" 2>/dev/null | head -12
echo "===== NDS 目录内容 ====="
ls -1 "$ROM/nds" 2>/dev/null | head -12

echo
echo "===== 其它可能的 ROM 位置 ====="
for p in /storage/emulated/0/EASYROMS "$CARD/EASYROMS" /storage/emulated/0/roms "$CARD/roms"; do
  [ -d "$p" ] && echo "  存在: $p ($(find "$p" -maxdepth 2 -type f 2>/dev/null | wc -l) 文件)"
done
