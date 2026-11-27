@echo off
chcp 65001 >nul
rem 2026-11-17 aihub.by=AARON-M75Q/opencode/rg353v 鐢ㄩ€? 涓€閿妸 32GB 闀滃儚鍐欏叆 RG353V eMMC
setlocal
set IMG=E:\rg353v\img\sd32_emmc_v6.img
set EMMC_SECTORS=61071360
set DEV=/data/local/tmp/emmc.img

echo ============================================
echo  RG353V eMMC 涓€閿畨瑁?echo  闀滃儚: %IMG%
echo  鐩爣: eMMC (61,071,360 鎵囧尯 / 31.3 GB)
echo ============================================
echo.

if not exist "%IMG%" (
  echo [閿欒] 鎵句笉鍒伴暅鍍?%IMG%
  pause & exit /b 1
)

echo [1/6] 妫€鏌ヨ澶囪繛鎺?..
adb get-state >nul 2>&1
if errorlevel 1 (
  echo [閿欒] 娌℃湁妫€娴嬪埌 adb 璁惧锛岃纭 USB 宸茶繛鎺ヤ笖绯荤粺宸插惎鍔?  pause & exit /b 1
)
adb shell getprop ro.lineage.version

echo.
echo [2/6] 妫€鏌ヨ澶囦笂鐨勯暅鍍?..
for /f "usebackq delims=" %%i in (`adb shell stat -c %%s %DEV% 2^>nul`) do set REMOTE=%%i
if "%REMOTE%"=="31268536320" (
  echo      宸插瓨鍦ㄤ笖澶у皬姝ｇ‘锛岃烦杩囨帹閫?) else (
  echo      鎺ㄩ€侀暅鍍忥紙31 GB锛岀害 20 鍒嗛挓锛?..
  adb push "%IMG%" %DEV%
  if errorlevel 1 ( echo [閿欒] 鎺ㄩ€佸け璐?& pause & exit /b 1 )
)

echo.
echo [3/6] 瀹氫綅 eMMC 璁惧鑺傜偣...
for /f "tokens=1,2,3" %%a in ('adb shell cat /proc/partitions ^| findstr /r /c:"^ *[0-9]* *[0-9]* *%EMMC_SECTORS% "') do set MAJOR=%%a& set MINOR=%%b& set NAME=%%c
if "%NAME%"=="" (
  echo [閿欒] 鎵句笉鍒?%EMMC_SECTORS% 鎵囧尯鐨勫潡璁惧锛屽凡涓锛堢粷涓嶇寽娴嬶級
  adb shell cat /proc/partitions
  pause & exit /b 1
)
echo      鎵惧埌 eMMC 鑺傜偣: %NAME%
adb shell cat /sys/block/%NAME%/size

echo.
echo [4/6] 鍗冲皢鍐欏叆 /dev/block/%NAME%锛岃繖浼氭竻绌?eMMC 涓婄殑鍘熷巶绯荤粺锛?set /p OK=杈撳叆 YES 缁х画锛?if /i not "%OK%"=="YES" ( echo 宸插彇娑?& pause & exit /b 0 )

echo.
echo [5/6] 鍐欏叆涓紙绾?30-50 鍒嗛挓锛岃鍕挎柇鐢碉級...
adb shell "dd if=%DEV% of=/dev/block/%NAME% bs=4M conv=fsync"
if errorlevel 1 ( echo [閿欒] 鍐欏叆澶辫触 & pause & exit /b 1 )

echo.
echo [6/6] 鍥炶鏍￠獙...
adb shell "dd if=/dev/block/%NAME% bs=512 skip=64 count=1 2>/dev/null | head -c 5"
echo      涓婇潰搴旀樉绀?LDR锛坕dbloader 灏变綅锛?
echo.
echo 瀹屾垚銆傝鍏虫満銆佹嫈鍑?SD 鍗★紝鍐嶅紑鏈猴紙搴斾粠 eMMC 鍚姩锛夈€?pause

