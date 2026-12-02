echo '=== 已安装的模拟器包 ==='
pm list packages 2>/dev/null | grep -iE 'ppsspp|drast|retroarch|drastic' | head -10

echo '=== PPSSPP 配置 ==='
find /storage/emulated/0 /data/data -maxdepth 3 -iname 'ppsspp.ini' 2>/dev/null | head -5
ls -l /storage/emulated/0/PSP/SYSTEM/ 2>/dev/null | head -8

echo '=== DraStic 配置 ==='
find /storage/emulated/0 /data/data -maxdepth 4 -iname '*drast*' 2>/dev/null | head -10
ls -l /storage/emulated/0/DraStic 2>/dev/null | head -10

echo '=== RetroArch 着色器目录 ==='
ls -l /storage/emulated/0/RetroArch/ 2>/dev/null | head -12
ls -l /storage/emulated/0/RetroArch/shaders 2>/dev/null | head -5

echo '=== retroarch.cfg 视频相关 ==='
grep -E '^(video_driver|video_shader|video_shader_enable|video_smooth|video_scale_integer|video_threaded)' \
  /storage/emulated/0/Android/data/com.retroarch.aarch64/files/retroarch.cfg

echo '=== PPSSPP 图形相关键 ==='
grep -iE '^(InternalResolution|RenderingMode|SoftwareRenderer|TextureScaleFactor|FrameSkip|GraphicsBackend|iEnable.*|b.*)' \
  /storage/emulated/0/PSP/SYSTEM/ppsspp.ini | head -20

echo '=== DraStic 配置文件 ==='
ls -l /data/data/com.dsemu.drastic/files/DraStic/ 2>/dev/null | head -15
ls -l /data/data/com.gammaos.drasticsf/files/ 2>/dev/null | head -10

echo '=== RetroArch 着色器目录 ==='
ls /data/user/0/com.retroarch.aarch64/shaders 2>/dev/null | head -10
ls /data/user/0/com.retroarch.aarch64/shaders/shaders_slang 2>/dev/null | head -8
ls /data/user/0/com.retroarch.aarch64/shaders/shaders_glsl 2>/dev/null | head -8

echo '=== DraStic 设置文件 ==='
ls -l /data/data/com.dsemu.drastic/shared_prefs/ 2>/dev/null | head -10
ls -l /data/data/com.dsemu.drastic/files/DraStic/config/ 2>/dev/null | head -10
grep -l -i 'resolution' /data/data/com.dsemu.drastic/shared_prefs/*.xml 2>/dev/null | head -3

echo '=== 卡上的 PSP / NDS ROM ==='
ls /storage/emulated/0/ROMs/ 2>/dev/null
ls /storage/emulated/0/ROMs/psp 2>/dev/null | head -5
ls /storage/emulated/0/ROMs/nds 2>/dev/null | head -5


