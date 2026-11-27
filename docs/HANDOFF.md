# RG353V · Android 14（GammaOS Next）交接文档

> 生成日期：2026-11-08。本文档的目标是让另一台机器（公司网络的小主机）从零接手，
> 不需要原机器的任何上下文。所有"已核实"结论都附带取证方式；没有取证的写"未验证"。

## 1. 目标与验收

在 Anbernic RG353V（SoC RK3566，2 GB 内存）上运行 Android 14 的 GammaOS Next：
GammaOS 的游戏壳（gammaos-nano / drastic-nano）+ GammaOS 的 framework 补丁
（长按电源弹游戏内菜单、退出游戏回主菜单 XMB）+ 系统级精简。

**验收标准**
1. SD 卡启动（不写 eMMC），开机进系统，屏幕 / 触摸 / 手柄 / 音频正常；
2. 长按电源弹出游戏内浮层；
3. 退出游戏回到主菜单；
4. 系统内存占用低于当前 LineageOS 21 GSI（基线见 §2.5）。

## 2. 已核实的事实

### 2.1 设备
| 项 | 值 | 来源 |
|---|---|---|
| 型号标识 | `ro.product.model = RG353P`（实际是 RG353V 双系统版） | 前一期实测，见仓库根 `README.md` |
| SoC / 内核 | RK3566 / Linux 5.10 | 同上 |
| vendor API level | 33（Android 13） | `getprop ro.vendor.api_level` |
| VNDK | 33 | `getprop ro.vndk.version` |
| DTB compatible | `rockchip,rk3566-rk817-tablet` | 设备树 |
| 内存 | MemTotal 2,004,076 kB | `/proc/meminfo` |
| ABI | 仅 arm64-v8a | — |
| 分区 | security/uboot/trust/misc/dtbo/vbmeta/boot/recovery/cache/metadata/baseparameter/**super**/userdata | Beta3 的 `parameter.txt`，见 §2.4 |

已在真正 Android 14（LOS21 GSI）上验证通过的：屏幕、触摸、按键、音频、DRM 直绘 60 帧、
手柄 8 设备、背光控制。**未解决**的是 framework 补丁与系统裁剪，这两项只能靠重编系统。

### 2.2 上游仓库的真实性质（重要，别重走弯路）

| 仓库 | 结论 | 取证 |
|---|---|---|
| `TheGammaSqueeze/GammaOSNextDistribution-14`（分支 `develop`，HEAD `fb4ecbf9ec`，2026-10-26） | **唯一能编出 A14 系统镜像的源码树**：完整 LOS21/AOSP 树（49 个顶层目录，含 `prebuilts`、`build`、`gammaos`、`lineage_patches_unified`）。`build.sh`：`lineage_build_unified/buildbot_unified.sh treble 64VN` → `lunch lineage_arm64_bvN` → `make installclean` → `systemimage`，产物重命名为 `lineage-21.0-*.img`；并设 `OVERRIDE_PRODUCT_COMPRESSED_APEX=false` | GitHub API 列目录 + 读取 `build.sh` |
| `TheGammaSqueeze/rk-android14`（`main`） | **只是 BSP overlay**，根目录仅 `README.md`、`device/`、`external/`、`kernel-6.1/`；README 明确要求先按 Khadas Edge2（RK3588）文档下载完整 AOSP，再用本仓库文件替换。单独 + CoreVendor **组不出可编译树** | GitHub API 列目录 + 读 README |
| `TheGammaSqueeze/GammaOSCoreVendor`（分支 `rk3566`） | **预编译 vendor 打包器**，不是源码：只有 `build.sh`、`vendor/`（已编译文件系统）、`mke2fs`/`e2fsdroid`、`selinux_contexts.txt`。`build.sh` 注释写的是 TrimUI Brick（Allwinner A133）的 mke2fs 参数 | 读 `build.sh` |
| `TheGammaSqueeze/RG353VKernel`（`main`） | Linux 内核源码，含 `build.config.*`、`arch/`、`drivers/`；用于重编 boot.img，本次未开始 | GitHub API 列目录 |
| `llj503/GammaOSNext-PokectAis` | RK3562 的**改镜像**流程（不是编译）：从官方 GammaOS 镜像取出 p4 system/p5 vendor，用 debugfs/mtools 注入文件后重新拼分区。可参考其分区偏移与打包思路，但它的 `build_v26_ngp.sh` 不编 AOSP | 读 README 与 `image_build/` 目录 |

**结论（对原任务第 1 步的回答）**：`rk-android14 + CoreVendor(rk3566)` 不能组成可编译的
RK3566 Android 14 树。可执行的路径只有一条：用 `GammaOSNextDistribution-14` 编 **system.img**，
vendor/boot 沿用 GammaOS Core Beta3（Android 13 vendor，API 33），再组装 SD 卡镜像。
Android 14 系统 + API 33 vendor 的兼容性已由现役 LOS21 GSI 在同一台上证明（能开机、外设正常）。

### 2.3 GammaOS 补丁在哪
`GammaOSNextDistribution-14/lineage_patches_unified/` 下有：
- `patches_platform/frameworks_base`（长按电源、浮层等平台补丁）
- `patches_treble/`（`system_core`、`treble_app`、`device_phh_treble`、`vendor_lineage` 等）
- `patches_treble_prerequisite/frameworks_base`（编译前置补丁）
- `patches_platform_personal/`、`patches_treble_personal/`

**未验证**：该树 checkout 后这些补丁是否已经 apply 到源码里（该仓库是"打好的树"，
`bootstrap.bash` 负责 apply）。接手后第一件事是 `git log -1` + 在 `frameworks/base` 里
grep `show_overlay` / `app_launched`，确认补丁存在。

### 2.4 GammaOS Core Beta3 固件结构（已实测）
文件：`tools/GammaOS_RG353V/Firmware/GammaOS_Core_Beta3_RG_353.img`（3,615,197,770 字节）

- 文件头是 `RKFW`（Rockchip 打包格式），**不是磁盘镜像**，所以 `fdisk/sgdisk` 看不到分区。
- 内嵌 `RKAF` 头在偏移 `0x6ea26`，分区表如下（`scripts/rkfw_extract.py --list` 的输出）：

| 分区 | 包内偏移 | 跨度（到下一分区） |
|---|---|---|
| package-file | 0x6f226 | 2048 |
| bootloader (MiniLoaderAll.bin) | 0x6fa26 | 454,656 |
| parameter | 0xdea26 | 2,048 |
| uboot | 0xdf226 | 4,194,304 |
| misc | 0x4df226 | 49,152 |
| **boot** | 0x4eb226 | 51,943,424 |
| dtbo | 0x3674a26 | 4,194,304 |
| vbmeta | 0x3a74a26 | 1,048,576 |
| recovery | 0x3b74a26 | 100,663,296 |
| baseparameter | 0x9b74a26 | 1,048,576 |
| **super** | 0x9c74a26 | 3,451,142,144（Android sparse） |

- `parameter.txt` 给出的 eMMC GPT 布局（`mtdparts`，单位 512 字节扇区）：

```
security@0x2000(0x2000), uboot@0x4000(0x2000), trust@0x6000(0x2000), misc@0x8000(0x2000),
dtbo@0xa000(0x2000), vbmeta@0xc000(0x800), boot@0xc800(0x18c4b), recovery@0x2544b(0x30000),
backup@0x5544b(0xc0000), cache@0x11544b(0xc0000), metadata@0x1d544b(0x8000),
baseparameter@0x1dd44b(0x800), super@0x1ddc4b(0xa99000), swap@0xc76c4b(0x300000),
userdata:grow@0xf76c4b
```

- 已解出的分区放在 `work/beta3/`：`boot.img`(49.5 MB)、`dtbo.img`(4 MB)、`vbmeta.img`(1 MB)、
  `uboot.img`(4 MB)、`baseparameter.img`(1 MB)、`misc.img`(48 KB)、`parameter.img`(2 KB)、
  `bootloader.img`(444 KB)。`super.img`(3.45 GB) 在
  `tools/GammaOS_RG353V/Firmware/extracted/super.img`（Android sparse，921600×4096）。

### 2.5 SD 启动参考布局
`tools/GammaOS_RG353V/Firmware/dArkOS_RG353v_trixie_08282026.img`（7.5 GiB，Linux，**能在 RG353V 从 SD 启动**）的 GPT：

| # | 起始扇区 | 大小 | 名称 |
|---|---|---|---|
| 1 | 16384 | 4 MiB | uboot |
| 2 | 24576 | 4 MiB | resource |
| 3 | 32768 | 99 MiB | dArkOS_Fat |
| 4 | 237568 | 7.3 GiB | rootfs |

Pocket AIS（RK3562）的 Android SD 镜像 `images/pa.img` 布局类似：`uboot@16384`、`resource@24576`、
`system@237568`、`vendor@7200768`、`cache`、`metadata`、`misc`、`userdata`。
**未验证**：RG353V 的 Android SD 镜像是否也用 `uboot + resource` 这套（Rockchip BootROM 从
SD 的 LBA64 读 idbloader，u-boot 再读 resource 里的 DTB）。需要实测或参考 Anbernic 官方 SD 镜像。

### 2.6 内存基线（验收对比用，2026-11-07 实测）
当前 DSU 里的 LOS21 GSI（`google/lineage_arm64_bvN/tdgsi_arm64_ab:14/AP2A.240905.003`，SDK 34）：

- `MemTotal 2,004,076 kB`，`MemFree 366,520 kB`，`MemAvailable 924,824 kB`
- `dumpsys meminfo` RSS：system 390,960K；systemui 338,396K；launcher3 239,120K

## 3. 目标机器要求

| 项 | 最低 | 建议 |
|---|---|---|
| 系统 | x86_64 Linux | **Ubuntu 22.04 或 24.04**（官方 AOSP/LOS21 验证过的组合） |
| CPU | 8 线程 | 16 线程以上 |
| 内存 | 24 GB（GSI 构建） | 32–64 GB；`-j` 取 `内存GB/3` 左右 |
| 磁盘 | 250 GB 空余（源码 ~28 GB + out ~80–120 GB） | 400 GB |
| 网络 | 能稳定下载 ~25 GB（GitHub） | — |
| JDK | 17 | OpenJDK 17 |
| Python | **3.8–3.11**（3.12+ 会因 `imp` 模块缺失失败） | 3.11 |
| 其他 | `git ccache bison flex g++-multilib libssl-dev libncurses-dev zip unzip rsync lz4` 等 | 见 §4.1 |

**不要用 Ubuntu 26.04 直接编**：本机实测系统 Python 是 3.14，AOSP 14 的 soong 与部分脚本会失败；
若只能用 26.04，需另装 Python 3.11（本机做法：python-build-standalone 解压到 `~/toolchains/python`，
构建时把 `bin` 放到 PATH 最前）。同理，GCC 15 编 host 工具可能触发新警告，建议 22.04/24.04。

## 4. 从零到 SD 镜像的步骤

### 4.1 环境准备（Ubuntu 22.04/24.04）
```bash
sudo apt update
sudo apt install -y openjdk-17-jdk ccache bison build-essential flex g++-multilib \
  git-lfs gnupg gperf imagemagick libc6-dev-i386 libgl1-mesa-dev libncurses-dev \
  libssl-dev libx11-dev libxml2-utils lz4 schedtool xsltproc zip unzip \
  zlib1g-dev python3-protobuf rsync fontconfig android-sdk-libsparse-utils
sudo apt install -y python3.11 python3.11-venv   # 若系统默认不是 3.11
```
建议 `ccache` 打开（`export USE_CCACHE=1 CCACHE_DIR=$HOME/.ccache`，`ccache -M 50G`）。

### 4.2 拉源码（约 25–28 GB，depth=1）
```bash
mkdir -p ~/aosp && cd ~/aosp
bash scripts/fetch_sources.sh            # 默认直连，5 次重试，成功后检查 build/ 与 frameworks/
```
> 教训：27 GB 单包直传在本机连续失败（`fetch-pack: invalid index-pack output` / TLS 中断）；
> 本机直连速度仅约 70 KB/s。公司网络若也慢，用 `scripts/fetch_tree_incremental.sh` +
> `scripts/fetch_checkout_dirs.sh` 按目录增量拉取（已修好失败检测，可续传）。
>
> **2026-11-08 更新（重要）**：本机改用 `codeload` 的 tar.gz 直连测到 1.27 MB/s（原约 70 KB/s），
> 而 git 单包 clone 仍然失败、partial clone 逐目录 checkout 只有约 11 KB/s。
> **新机器优先用 tar.gz**：
> `curl -L -o gammaos14.tar.gz https://codeload.github.com/TheGammaSqueeze/GammaOSNextDistribution-14/tar.gz/develop`，
> 解包后 `mv GammaOSNextDistribution-14-develop gammaos14`；git 只用于内核、BSP overlay 这类小仓库。
> 注意 tar 包里没有 `.git`，需要提交号就记录 `fb4ecbf9ec`。

固定提交：`develop` 分支 `fb4ecbf9ec`（2026-10-26）。如需可复现，clone 后 `git log -1` 核对。

### 4.3 编 system.img
```bash
cd ~/aosp/gammaos14
source build/envsetup.sh
lunch lineage_arm64_bvN
# 官方入口（带 GammaOS 的 APEX/命名处理）：
bash build.sh nosync          # = buildbot_unified.sh treble 64VN nosync
# 或者手工只编 system：
m -j$(nproc) systemimage
```
产物：`out/target/product/arm64_bvN/system.img`（`build.sh` 会另存为 `out/home/build-output/lineage-21.0-*.img`）。

**首次成功判据**：`system.img` 生成、`out/.../system/build.prop` 里 `ro.build.version.sdk=34`。

### 4.4 解包 Beta3（拿到 vendor / boot / DTB）
```bash
python3 scripts/rkfw_extract.py Firmware/GammaOS_Core_Beta3_RG_353.img --list
python3 scripts/rkfw_extract.py Firmware/GammaOS_Core_Beta3_RG_353.img --extract work/beta3
# super.img 需要 Android sparse 解包：simg2img super.img super.raw.img，再 lpunpack 拆 system/vendor/product
```
`lpunpack` 不在 apt 包里，需要从 AOSP `system/extras/partition_tools` 编译，或用
`lpmake/lpunpack` 的预编译包。**未验证**：super 内 vendor 的实际大小与 VNDK 内容。

### 4.5 组装 super（system 用自己的，vendor 用 Beta3 的）
```bash
lpmake --device-size <与 Beta3 super 相同> \
  --metadata-size 65536 --metadata-slots 2 \
  -o super.img \
  -p system:readonly:<system.img 大小>:<组名> \
  -p vendor:readonly:<vendor.img 大小>:<组名> \
  --image system=system.img --image vendor=vendor.img
```
**未验证**：Beta3 的 super 分组名/大小需先用 `lpdump` 读出，再按原样重建，否则设备侧
`super_empty`/dm-linear 映射会不匹配。

### 4.6 做 SD 卡镜像（两条路线，按可行性排序）
**路线 A（推荐先试）：Anbernic SDDiskTool**
`tools/GammaOS_RG353V/SDDiskTool/` 是官方工具，输入是 RKFW update 镜像，输出可启动 SD。
需要先把新 super 装回 RKFW（`AFPTool -pack` + `RKImageMaker`，Windows 工具在
`tools/GammaOS_RG353V/RKDevTool/bin/`；Linux 可用 `afptool`/`rkImageMaker` 的开源版本）。
**未验证**：SDDiskTool 是否接受非官方签名的 RKFW；AFPTool 在本机对 Beta3 报过一次 CRC 失败，
所以最终用 Python 直接解析（见 §2.4）。

**路线 B：自建 GPT 镜像**
按 dArkOS/pa.img 的布局写：LBA64 放 idbloader（来自 Beta3 bootloader/MiniLoaderAll），
`uboot@16384`、`resource@24576`（放 RG353V 的 DTB/logo），随后 `misc`、`dtbo`、`vbmeta`、
`boot`、`recovery`、`baseparameter`、`super`、`userdata`。用 `sgdisk` + `dd` 拼装。
**未验证**：RG353V 的 u-boot 是否按 GPT 名字找分区（Rockchip u-boot 通常读 `parameter`/GPT）。

**安全**：只写 SD 卡；写之前必须确认目标盘符（`lsblk -o NAME,SIZE,MODEL,SERIAL`）。
绝不写 eMMC；需要写 eMMC 前必须先问用户。

### 4.7 刷写与验证
```bash
# Linux：确认 /dev/sdX 是读卡器后再写
sudo dd if=out.img of=/dev/sdX bs=4M status=progress conv=fsync
# Windows：Rufus 选择 DD 模式
```
验证（adb over USB）：
```bash
adb shell getprop ro.build.version.sdk          # 期望 34
adb shell getprop init.svc.gammaos-nano         # 期望 running
adb shell logcat -d | grep -E "GammaOSNano|AHB flip"
adb shell 'cat /proc/meminfo | head -3'
# 长按电源 → 浮层；退出游戏 → XMB
```

## 5. 脚本清单（本包 `scripts/`）

| 脚本 | 用途 | 用法 |
|---|---|---|
| `fetch_sources.sh` | 直连克隆 Distribution-14（depth=1，5 次重试，校验 build/ 与 frameworks/） | `bash scripts/fetch_sources.sh [目录]` |
| `fetch_tree_incremental.sh` | 网络差时用：tree:0 部分克隆 + 逐目录 sparse-checkout | `bash scripts/fetch_tree_incremental.sh` |
| `fetch_checkout_dirs.sh` | 配合上面：对已有 partial clone 逐目录 checkout（已修失败检测，可续传） | `bash scripts/fetch_checkout_dirs.sh [目录]` |
| `rkfw_probe.py` | 探测 RKFW/RKAF 结构 | `python3 scripts/rkfw_probe.py fw.img` |
| `rkfw_extract.py` | 列出/提取 RKFW 内分区（实测可用） | `python3 scripts/rkfw_extract.py fw.img --list` / `--extract work/beta3` |
| `wsl_probe_proxy.sh` / `wsl_speedtest.sh` | 仅本机排查用 | — |

## 6. 本机已完成 / 未完成

**已完成**
- 环境：WSL2 Ubuntu 26.04，`.wslconfig` 22 GB 内存 / 16 核 / 32 GB swap；JDK17、ccache、构建依赖；
  Python 3.11.13 独立工具链。
- 原料核查（§2.2）与 Beta3 结构解析（§2.4）、小分区提取、SD 布局参考（§2.5）。
- 设备基线采集（§2.6）。
- 部分克隆进度：2.3 GB / ~25 GB（直连约 70 KB/s，不可用）。

**未完成**
- 源码完整落地、`lunch`/`m` 首次构建、super 组装、SD 镜像、设备验证、framework 补丁实测、
  内存对比。

## 7. 风险与待决策

1. **vendor 兼容**：A14 system + A13 vendor（API 33）。GSI 已证明可用，但自编系统可能缺少
   GSI 里的兼容层（如 `android.hardware.light-V2-ndk.so` 曾需手工补）。构建后先对比 GSI 的
   `system/etc/vintf` 与 `vendor/etc/vintf` 清单。
2. **SD 启动链**：路线 A/B 都未验证；先做小镜像试启（只 boot+vendor+最小 system）能省时间。
3. **磁盘**：源码 28 GB + out 80–120 GB + 固件副本 7 GB，目标机至少留 250 GB。
4. **构建入口**：`buildbot_unified.sh` 可能内含 `repo sync`/patch apply 逻辑，`nosync` 是否完全跳过
   需在树上确认；若它要求 `.repo`，则该仓库的单仓结构可能不完整，需要 `bootstrap.bash`。
5. **补丁是否已 apply**：见 §2.3，先 grep 再决定是否跑 `apply_patches.sh`。

## 8. 参考
- `https://github.com/TheGammaSqueeze/GammaOSNextDistribution-14`（develop，`fb4ecbf9ec`）
- `https://github.com/TheGammaSqueeze/rk-android14`（Khadas RK3588 BSP overlay）
- `https://github.com/TheGammaSqueeze/GammaOSCoreVendor`（rk3566，预编译 vendor 打包器）
- `https://github.com/TheGammaSqueeze/RG353VKernel`
- `https://github.com/llj503/GammaOSNext-PokectAis`（RK3562 改镜像流程，可参考打包/分区）
