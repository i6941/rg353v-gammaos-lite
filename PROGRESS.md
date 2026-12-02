# PROGRESS（上下文交接用）

更新时间：2026-11-08。本文件只写「换会话后必须知道」的内容；细节看 `docs/`。

## 当前目标（2026-11-09 设定，状态更新见本节末尾）
1. 下载 `GammaOSNextDistribution-14`（develop, `fb4ecbf9ec`）到 WSL `/home/aosp`，gzip 校验通过；
2. 用源码自带 `system/extras/partition_tools` 编出 `lpdump`/`lpmake`/`lpunpack`，读出 Beta3 super 的真实元数据；
3. `lunch lineage_arm64_bvN` + `m systemimage` 产出 `ro.build.version.sdk=34` 的 system.img；
4. 自编 system + Beta3 vendor 重组 super，再按 SDDiskTool 或自建 GPT 做 SD 镜像；
5. 设备验证在家里的 RG353V 上做，本机只到「产出候选镜像」为止。

看门狗：`scripts/watch_download.sh` 在后台盯着下载，校验失败会自动重下（最多 3 次），
结束时打印 `DOWNLOAD_OK` / `DOWNLOAD_FAILED` 并唤醒会话。

### 环境事实（2026-11-10 换盘后更新）
- 主机 AARON-M75Q：Ryzen 5 PRO 4650GE 6 核 12 线程 / 32 GB / Win11 26300，插槽 AM4。
- 盘：**C 系统盘 350 GB（1TB NVMe 上）**、**D 工作盘 604 GB（同为该 NVMe，卷标 WORK）**、E 机械盘（ARCHIVE）归档。
  `D:\tools`、`D:\workspace`、`D:\rg353v` 路径不变，且现在都在 SSD 上。
- WSL 3.0.3.0 + Ubuntu-22.04.5，实例已整体迁到 `D:\WSL\Ubuntu-22.04`（SSD），swap 32 GB 在 `D:\WSL\swap.vhdx`。
  `.wslconfig` 仍是 memory=24GB / processors=10。Linux 内路径不变：源码在 `/home/aosp/tree`（HEAD `fb4ecbf9ec`）。
- 实例内已装：OpenJDK 17.0.20.1、ccache 4.5.1（上限 50 GB）、Python 3.10.12、bison/flex/g++-multilib 等全套。
- 原始固件在 `D:\rg353v\img`：Beta3 3,615,197,770 B（SHA256 `2c417c69…bc93` 已验证）、EMMC 版、dArkOS 参考镜像、解出的 `super.img`。

### 已排除的方向（别再重试）
- **git clone 拉源码**：27 GB 单包，直连反复 `invalid index-pack`；`--depth 1` 走 gh-proxy 握手成功但 pack 传输 0 字节。
- **gh-proxy 拉 tar 包**：静态文件能到 10 MB/s，但这个仓库生成的 tar 包每次都在 ~51 MB 处被截断。
- **其它镜像**：ghproxy.net / mirror.ghproxy / hub.gitmirror / github.moeyy.xyz / gh.llkk.cc / gitproxy.click 均不可用或无 Range。
- **断点续传**：codeload 不支持 Range（`curl: (33)`），中断必须从零重下。
- **从家里机器转文件**：对端只开 8787(AgentBus) 和 45278(OpenCode)，无 SMB/SSH，3.6 GB 级别文件传不过来；且本机原料已齐，不需要。

### 当前假设（未验证）
- 自编 system（API 34）+ Beta3 vendor（API 33）能组合；GSI 在同机跑通只是旁证，不等于自编系统可行。
- ext4 扫描给出 system≈3.23 GB、vendor≈319 MB，但 super 的分组名/extent 必须用 lpdump 读，不能拿扫描值做 lpmake。
- SD 启动链未验证：SDDiskTool 是否接受自建 RKFW、或自建 GPT 能否被 Beta3 的 u-boot 识别，都还没有证据。

### 进度（2026-11-11 更新）
1. ✅ 源码完整：166 GB，`scripts/verify_worktree.sh` 输出 `WORKTREE_COMPLETE`（49/49 顶层条目、`git status` 0 行、HEAD `fb4ecbf9ec9`）
2. ✅ GammaOS 补丁存在：`app_launched` 命中 `PhoneWindowManager`/`Task`/`RootWindowContainer` 等，`show_overlay` 命中 `PhoneWindowManager`/`PowerManagerService` 等
3. ✅ `lunch lineage_arm64_bvN-ap2a-userdebug` 成功（`BUILD_ID=AP2A.240905.003`，release 取自 `vendor/lineage/vars/aosp_target_release` = ap2a）
4. ✅ `lpdump`/`lpmake`/`lpunpack` 编译成功（`m -j10` 用时 15:13，产物在 `out/host/linux-x86/bin/`）
   - 首次失败原因：`/home/aosp/.ccache` 是 0 字节文件而非目录 → `rm -f` + `mkdir -p` + `ccache -M 50G` 后重跑成功
   - `lpdump super.raw.img` 已读出 Beta3 真实元数据，存于 `docs/beta3-super-lpdump.txt`：
     Slot 0、metadata v10.0、slot count 2、max size 65536；**唯一分组 `rockchip_dynamic_partitions`**；
     system 6,653,200 扇区 @ 2048、system_ext 800、vendor 644,536 @ 6658048、product 800、odm 800
5. ✅ `m -j10 systemimage` 成功：`out/target/product/tdgsi_arm64_ab/system.img` = 4,054,941,696 B，
   `system/build.prop` 里 `ro.build.version.sdk=34`（构建完成于 2026-11-12 04:43）
6. ✅ 重组 super：`scripts/make_super.sh` 用自编 system + Beta3 的 system_ext/vendor/product/odm，
   设备大小取 parameter.txt 的 5,689,573,376 B；产物 `super_new.img`（同尺寸），
   `lpdump` 复核为 metadata v10.0、双 slot、分组 `rockchip_dynamic_partitions`、5 个分区 extents 正确；
   已复制到 `D:\rg353v\img\super_new.img` 与 `lpdump_new.txt`
   - 踩坑：`lpmake -p` 的 size 参数是**字节**不是扇区，第一次按扇区传导致 `image greater than its size`，已修正
7. ✅ 产出 SD 镜像（自建 GPT 路线）：`scripts/make_sd_image.sh` + `scripts/make_gpt.py` 生成 16 GiB raw 镜像，
   校验通过：`sgdisk -p` 正确读出 14 个分区且无重叠；LBA64 处为 `LDR ` 魔数（MiniLoaderAll）；
   `boot@51200` 为 `ANDROID!` 魔数；用 `losetup -o` 挂出 super 区后 `lpdump` 读到 metadata v10.0、
   分组 `rockchip_dynamic_partitions`、system/system_ext/vendor/product/odm 五个 extents 正确
   - 踩坑 1：保护性 MBR 的分区记录必须放在偏移 446（不是 440），否则 `sgdisk` 报 `Invalid partition data!`
   - 踩坑 2：`userdata` 起始扇区应为 0xf76c4b = 16,215,115（等于 swap 结束处），原先写成 16,209,115 会与 swap 重叠
   - 踩坑 3：`boot.img` 是 101,452 扇区，比 eMMC 布局的 0x18c4b(101,451) 多 1 扇区，recovery 起点相应后移到 152,652、长度 196,607
   - 产物：`/home/aosp/sd_rg353v.img` 与 `D:\rg353v\img\sd_rg353v.img`（17,179,869,184 B），
     前 100 MB SHA256 两边一致（`59f4f08d…cbf72`）
   - 已知缺口：`recovery.img` 未从固件解出，recovery 分区为空（不影响正常开机）

### 交付物清单
| 文件 | 大小 | 说明 |
|---|---|---|
| `E:\rg353v\img\sd64_rg353v.img` | 64,021,856,256 B | **写卡用这个**：按 64 GB 卡（125,042,688 扇区）生成，userdata 51.9 GiB，开机自动铺满 |
| `E:\rg353v\img\sd_rg353v.img` | 17,179,869,184 B | 16 GiB 版本（userdata 8.3 GiB），仅作备份/试机 |
| `E:\rg353v\img\card_backup.img` | 64,021,856,256 B | 原卡完整备份（写卡前的只读镜像） |
| `D:\rg353v\img\super_new.img` | 5,689,573,376 B | 重组后的 super（自编 system + Beta3 vendor） |
| `D:\rg353v\img\lpdump_new.txt` | 1,597 B | 新 super 的 lpdump 复核结果 |
| `docs/beta3-super-lpdump.txt` | — | Beta3 原 super 的 lpdump（重组参数来源） |
| `tree/out/target/product/tdgsi_arm64_ab/system.img` | 4,054,941,696 B | A14 system（sdk=34） |

### 写卡（2026-11-13 完成）
- `E:\rg353v\img\sd64_rg353v.img` 已直接写入物理磁盘 3（TF 卡）：64,021,856,256 字节，
  日志 `E:\rg353v\img\write_card.log`，16:06:25 完成，16:06:26 回读校验：
  LBA64 = `LDR f`、sector 51200 = `ANDROID!`、sector 152652 = `ANDROID!` → `DONE`
- Windows 侧现在显示该盘为 GPT / Healthy 但没有卷（分区类型是 Linux 8300 和 0700，属正常）。
- 下一步：插卡到 RG353V 开机验证。

### 设备验证（进行中）
1. ✅ 2026-11-13 用户实测：SD 卡插入 RG353V **能够正常启动**，画面正常（"能启动，看着还不错"）
   - ✅ 长按电源弹出 GammaOS 浮层（截图显示 MEM 987/1957 MB、CPU 6.7%、电量 100%，
     菜单含 关机/重启/Close app/设置/Kill all background apps）→ framework 补丁 `show_overlay` 生效
   - 系统显示 "GammaOS Next Lite" 是**预期行为**：`vendor/lineage/build/core/main_version.mk`
     第 17 行写明 `lite = everything else (bvN, bvS, bfN...), branded "GammaOS Next Lite"`，
     第 27 行 `GAMMAOS_VARIANT_TAG := Lite`；`device/phh/treble/lineage_arm64_bvN.mk` 里
     `PRODUCT_MODEL := GammaOS Next Lite`；`ro.lineage.version=GammaOS_Next_Lite_v1.5.0`
2. 待确认项：`ro.build.version.sdk` 是否 34、`init.svc.gammaos-nano` 是否 running、
   长按电源是否弹浮层、退出游戏是否回 XMB、`MemAvailable` 与 LOS21 GSI 基线对比
   （基线：MemTotal 2,004,076 kB / MemAvailable 924,824 kB）
   - 2026-11-13 adb 实测：sdk=**34**、MemAvailable=**1,104,780 kB**（nano 未启动时）
   - 执行 `adb shell setprop persist.bootanim.skip_nano 0` 后 `gammaos-nano` 起来：
     `initialized 16 XMB systems`、`ps3xmb=1`、`Settings tree built: 225 nodes`，用户确认屏幕为 PSV 风格 XMB
   - **重启验证通过**：`adb reboot` 后 `sys.boot_completed=1`、`init.svc.gammaos-nano=running`（开机自动进 XMB），
     MemAvailable=**1,193,332 kB**（对比 LOS21 GSI 基线 924,824 kB，多出约 **268 MB**）

### 历史步骤（下载阶段，已完成）
1. 源码获取（2026-11-10 06:30 现状）：codeload tar 两次截断（5,135,601,664 B / 6,932,014,012 B，
   `gzip -t` 均失败，不支持 Range 无法续传）；逐文件下载不适用（树有 1,221,282 条）。
   现在用**分块 sparse-checkout**：`git clone --depth 1 --filter=blob:none --no-checkout` 得目录树（53 MB），
   再按顶层目录分批 `git sparse-checkout add` + `checkout` 只取这些路径的 blob。
   - 第 1 块（build art bionic bootable cts dalvik developers development device）已完成：
     **78 分 32 秒，9.5 GB，约 2 MB/s**（单流 tar 只有 300 KB/s，且会截断）
   - 第 2 批（frameworks libcore libnativehelper system hardware kernel）已完成（05:51）
   - 第 3 批（external packages）已完成（08:19，41 GB）
   - 2026-11-10 22:26 `prebuilts/clang` + `clang-tools` 完成（74 GB），22:35 `prebuilts/gcc` + `kernel-build-tools` 完成（75 GB），
   - 2026-11-11 09:23:58 最后一批（`android gammaos lineage* pdk platform_testing test tools treble_app trusty vendor`）完成，
     工作树 148 GB。完整性校验（`scripts/verify_worktree.sh`）发现 4 个顶层条目缺失：
     `.repo`、`sdk`、`toolchain`、`tools`（前两个是拆批时漏掉的，`tools` 也未签出），已执行
     `git sparse-checkout add sdk toolchain tools .repo` 后重新 checkout 补齐；
     `git status --short` 在此之前为 0 行，说明已签出部分无缺失/无改动。
     根因是 **git 报 `too many open files`（WSL 默认 1024 句柄）**；已在脚本里加 `ulimit -n 65536`，
     并把 `lfs.concurrenttransfers` 提到 16（仓库用 Git LFS 管理 gapps APK、rust dll、remoteexecution 二进制），
     然后重启该子批。重启后 .git 仍在缓慢增长（约 150 KB/s），瓶颈是网络。
   - 第 3 批（external packages）、第 4 批（prebuilts sdk toolchain）、第 5 批（其余）由 `scripts/fetch_sparse_batches.sh` 依次执行；
   第 1 次在 20:30 于 5,135,601,664 字节处 gzip 校验失败（截断），看门狗已自动从头重下，还好这次速度明显更快 → `bash scripts/watch_download.sh` 结束即校验；
2. `bash scripts/verify_source_tree.sh`（gzip + 目录结构 + grep `show_overlay`/`app_launched`）；
3. 解包后先读源码里的 `build.sh`，确认 lunch 目标和实际产物路径，再改 `scripts/build_system.sh` 里的假设；
4. 编 `lpdump/lpmake/lpunpack`，读 Beta3 super 真实元数据；
5. 编译 system.img → 重组 super → SD 镜像（设备验证需用户在家操作）。

### 优化（2026-11-13 首批，设备侧，持久化在 /data）
| 动作 | 结果 |
|---|---|
| `am force-stop com.android.settings` | 关闭手动打开的设置页（约 40 MB） |
| `stop bootanim` | 停掉仍在跑的 bootanimation（约 27 MB） |
| `pm disable-user com.android.launcher3` | nano 已是 home，禁用普通 launcher |
| `pm disable-user com.android.bips / dreams.phototable / stk / org.lineageos.recorder` | 打印/屏保/SIM 工具/录音机，本机用不上 |
| `com.android.printspooler` / `org.lineageos.updater` | 该构建里本来不存在，跳过 |
- 内存实测：MemAvailable 1,193,332 kB → **1,277,308 kB**（+84 MB；禁用 launcher3 与停 bootanim 是主要贡献）

### 发布准备（2026-11-13 起）
- 已把「开箱进 XMB」与「首次开机自动精简」写进构建配置（`device/phh/treble/lineage_arm64_bvN.mk` +
  `nano-lite-trim.sh/.rc`）
  - 第一轮重建（36:17）后发现 `PRODUCT_PROPERTY_OVERRIDES` 在 AOSP14/Soong 下不生效（build.prop 无该属性），
    改为 `PRODUCT_SYSTEM_PROPERTIES` 并在 rc 里加 `on post-fs-data setprop` 双保险
  - 第二轮重建 8:48 成功，`system/build.prop` 第 181 行确认 `persist.bootanim.skip_nano=0`
- 第五版已写入 TF 卡（2026-11-16 14:29:44 完成）：64,021,856,256 字节，
  回读校验 LBA64=`LDR`、51200=`ANDROID!`、152652=`ANDROID!` → `DONE`
  - 待验证：插回设备开机，确认「开箱进 XMB」「首次开机精简」「停 SurfaceFlinger 不黑屏」
  `lpdump`/魔数校验通过，已复制到 `E:\rg353v\img\sd64_v5.img`（SHA256 `3230436490…cc74d` 前后一致）
  - 相对第四版新增：`nano-lite-trim.sh` 里 `read_ahead_kb=1024`（SD 预读 128→1024）与 `vm.swappiness=20`
  - 这一版把设备侧的 B 组优化也固化进镜像：`nano-lite-trim.sh` 增加
    `settings put global window/transition/animator_animation_scale 0`、`svc wifi disable`、`svc bluetooth disable`
  - 与第三版合并后，全新刷机即为：开机进 XMB + 动画关 + 无线默认关 + 7 个无用包禁用 + nano 起来后停 SurfaceFlinger
- 设备侧 B 组优化（动画 0、Wi-Fi/蓝牙默认关）实测 MemAvailable 1,277,308 → 1,351,420 kB，但**尚未写进镜像**
- 待办：写卡（会清空 /sdcard）→ 真机重刷验证「开箱进 XMB + 自动精简」→（可选）重推 ROM → 文档/GitHub 发布

### eMMC 安装（RKFW 路线，2026-11-17）
- 结论：从 SD 启动时 eMMC 不可见（`/proc/partitions` 只有 mmcblk0=SD，`/sys/block` 无 mmcblk1），
  所以「在设备上 dd 装 eMMC」不可行；官方 GammaOS Core 也是用 RKFW 包 + RKDevTool 刷 eMMC（其固件头就是 `RKFW`）
- 已构建自用 RKFW 包：`work/update_rkfw.img`（5,853,630,602 B）
  - 组成：Beta3 的 boot/uboot/misc/dtbo/vbmeta/recovery/baseparameter/MiniLoaderAll + **我们的 super_new6.img**
  - `AFPTool -pack` → `work/update_rkaf.img`；`RKImageMaker -RK3566 ... -os_type:ANDROIDOS -storage:EMMC` → RKFW
  - `rkfw_extract.py --list` 校验通过，分区顺序与官方一致，super 偏移 0x9c75066（官方 0x9c74a26）
- 待办：设备进 Loader/MaskROM + RKDevTool 刷入（未执行，需用户确认）
  - **2026-11-18 刷写成功**：用 `work\update_min3_RK3568.img`（loader 取官方包内 `boot.bin` 453,056 B、
    芯片代号 `-RK3568`、只含 loader+parameter+super），RKDevTool 在 MASKROM 模式下刷入 eMMC 成功。
    设备重启后实测：`androidboot.storagemedia=emmc`、`ro.build.version.sdk=34`、
    `ro.lineage.version=GammaOS_Next_Lite_v1.5.0`、`sys.boot_completed=1`、`init.svc.gammaos-nano=running`、
    `lite-trim.log` 显示包禁用生效、`MemAvailable=1,133,524 kB` → **从 eMMC 启动我们的 A14 系统**
  - 失败路径记录（三次）：①loader 用 Beta3 解包的 454,656 B → `wrong hash of loader`；
    ②loader 用 RKDevTool 自带 457,152 B → 自检过但设备 `Check Chip Fail`；
    ③loader 对但芯片代号用 `-RK3566` → 仍 `Check Chip Fail`；最终 `-RK3568` + 官方 boot.bin 才通过
  - 2026-11-16 踩坑：`RKDevTool` 报 `wrong hash of loader`，用 `RKImageMaker -unpack` 自检确认为**包不合格**；
    根因不是体积（4.15 GB 的包同样失败），而是**包内 loader 用错**——必须用 RKDevTool 自带的
    `D:\rg353v\RKDevTool_Release_v2.96\MiniLoaderAll.bin`，不能用 Beta3 固件里解出的 `bootloader.img`
  - 换成自带 loader 后，两个包均通过自检 `Unpacking image success`：
    - `work\update_min2_rkfw.img` 4,154,212,906 B（loader+parameter+super）
    - `work\update_full_rkfw.img` 4,317,354,570 B（含 boot/dtbo/vbmeta/recovery/baseparameter）
### 发布材料（2026-11-14 已整理）
- `release/README.md`：镜像说明、产物校验值、构建步骤、刷写方式、已知风险（仅限已解锁设备、recovery 不配套）、
  以及 8 条踩坑清单
- `release/0001-gammaos-lite-defaults.patch`：`lineage_arm64_bvN.mk` 的 10 行改动
- `release/files/nano-lite-trim.sh|.rc`：首次开机精简与 nano/SF 互斥
- `release/scripts/`：`make_super.sh`、`make_sd_image.sh`、`make_gpt.py`、`fetch_sparse_batches.sh`、`verify_worktree.sh`

### 外置卡 ROM 接入（2026-11-20 验证通过）
- `nano-cardroms.sh` 改为等待 vold 挂载点 `/mnt/media_rw/<uuid>`（本机 SD 由 vold 挂载，`/dev/block/mmcblk1` 不存在），
  开机日志实测：`volume=/mnt/media_rw/00000000-0000-0000-0000-000000000003`，六个系统 bind 全部成功
- 扫描结果（nano 缓存行数）：NES **700**、SNES **950**、GBA 909、Genesis 532、N64 **219**、PSX **9**（5 个 chd + 4 个 pbp）
- N64 启动方式从 `custom-package`（外部 Mupen64Plus AE，nano 占 DRM 时无法出画面）
  改为 `libretro-core` + `mupen64plus_next_gles3_libretro_android.so`，用户实测**能加载进游戏**

## 两条并行的线

### A. RG353V Android 14（GammaOS Next）系统镜像
目标：SD 卡启动 A14 系统，带 GammaOS framework 补丁（长按电源浮层、退出游戏回 XMB），内存低于现役 LOS21 GSI。
现状：**只完成原料核查与交接，未开始编译**。

已核实：
- `rk-android14` 只是 Khadas/RK3588 BSP overlay，`GammaOSCoreVendor/rk3566` 只是预编译 vendor 打包器，二者组不出可编译树。
- 唯一可编的源码是 `TheGammaSqueeze/GammaOSNextDistribution-14`（develop，`fb4ecbf9ec`），`build.sh` → `lunch lineage_arm64_bvN` → `systemimage`。
- Beta3 固件是 RKFW 包，内嵌 RKAF 在 `0x6ea26`；分区表与提取脚本见 `scripts/rkfw_extract.py`，已解出 boot/dtbo/vbmeta/uboot/baseparameter/misc/parameter/bootloader 到 `work/beta3/`。
- 本机网络不可用：直连 GitHub 约 70 KB/s，代理单包克隆 22 MB 处停滞；partial clone 跑 9 小时只到 2.3 GB。

已排除：
- 用代理批量拉源码（用户流量有限，明确否决）。
- 在 NAS 上编译（4 核 7 GB，太慢）。
- 把 `rk-android14 + CoreVendor` 当整机树。

当前假设（未验证）：
- A14 system + Beta3 的 API 33 vendor 可行（现役 LOS21 GSI 已证明这条路能跑外设）。
- SD 启动走 Anbernic SDDiskTool，或按 dArkOS/pa.img 的 GPT 布局自建；两条都未实测。
- framework 补丁可能已在源码树里 apply，接手第一件事是 grep `show_overlay` / `app_launched`。

下一步：**构建已移交另一台电脑（2026-11-08 停止）。** 新机优先用 codeload tar.gz 拉源码（旧机实测 1.27 MB/s；
git 单包 clone 反复失败、逐目录 checkout 约 11 KB/s），解包后确认补丁 → `m -j systemimage` → 解 super → lpmake → SD 镜像 → 设备验证。

### B. 双机 OpenCode 互通（AgentBus）
目标：两台 Windows 机器上的 agent 互相投递需求+附件，各自本机执行，不暴露 OpenCode 服务。
现状：**服务端与应用侧已实现并本机验证，未部署**。

已验证：
- 零依赖 Node MCP 信箱 `tools/agentbus/server.mjs`：Bearer token 映射身份、8 个工具、磁盘队列、O_EXCL 接单锁（锁内重读）。
- 2026-11-08 补齐专家指出的 P1：发送幂等键、claim 租约+fencing（`renew_claim`、`attempt`）、保留期清理与孤立附件清理；
  `test-client.mjs` 在缩短租约的配置下 ALL PASSED（含过期回队列、旧 attempt 回写被拒）。
- `test-client.mjs` 双身份全流程 ALL PASSED，含并发抢单只有一个成功、`/tasks` 身份隔离。
- 绑定 ZeroTier 地址 `192.168.191.136:8788` 同样 ALL PASSED；错误 token 401。
- OpenCode `mcp list` 显示 `agentbus connected`；agent 在 Code Mode 调用 `tools.agentbus.poll_tasks()` 成功。

已排除：
- NAS 部署（用户质疑第三台依赖，改为放在常开的公司主机）。
- 两台各布一个信箱（两个队列语义分叉，配置翻倍）。
- 模式 A 远程直连（工具在对方机器执行，处理不了本机问题）。

下一步：公司主机按 `docs/AGENTBUS_DEPLOY_PROMPT.md` 部署；本机 `opencode.json` 指向它；真实跨机验收。

## 未完成：专家复审
- 第一轮（实现评审，gpt-expert）：已完成，四条意见已采纳并复测。
- 第二轮（方案选型是否最优）：**未完成**。claude-expert 600 s 超时；gpt-expert 502；claude-review 撞上
  `usage_limit_reached`（weekly limit，**2026-11-09 23:00 Asia/Shanghai 重置**）。
  期间产出的选型对比是工程判断，不是专家背书，已写进 Outline《AgentBus 双机互通：方案评审与 Windows 部署》。

## 关键路径
| 用途 | 路径 |
|---|---|
| 构建交接 | `docs/HANDOFF.md`、`docs/PROMPT.md`、`docs/BUILD_LOG.md` |
| 双机互通 | `docs/AGENTBUS.md`、`docs/AGENTBUS_DEPLOY_PROMPT.md`、`tools/agentbus/` |
| 远程直连 | `docs/REMOTE_OPENCODE.md` |
| 交接包 | `export/rg353v-a14-handoff-20261108.zip` |
| 设备基线 | GSI SDK 34；MemTotal 2,004,076 kB；MemAvailable 924,824 kB |

## 硬约束
不写 eMMC；设备重启前先说；源码不走代理；token 不进聊天/git；NAS 与共享服务变更先问。

## 坑：RetroArch 核心选项改错了文件（2026-11-20）

现象：在 `/storage/emulated/0/Android/data/com.retroarch.aarch64/files/retroarch-core-options.cfg` 里写
`mupen64plus-EnableNativeResFactor = "2"`，并把 `retroarch.cfg` 的 `global_core_options` 改成 true，
进游戏后 N64 仍是原生的 320x240 效果。

根因：RetroArch 1.22 实际读取的是按核心的覆盖文件：
`/storage/emulated/0/RetroArch/config/Mupen64Plus-Next/Mupen64Plus-Next.opt`
（里面有全部核心选项，`EnableNativeResFactor` 默认是 "0"）。全局那份在此机器上被它盖掉。

验证方法（无需用户操作）：
1. `log_verbosity = "true"` 后启动一次，日志落盘到
   `/storage/emulated/0/Android/data/com.retroarch.aarch64/files/logs/retroarch.log`；
   核心要不到值的选项会打印 `GET_VARIABLE: <key> - Invalid value.`，改对文件后该行消失。
2. GPU 占用 A/B：`/sys/class/devfreq/fde60000.gpu/load`。
   factor=0 时 46–63%，factor=2 时 92–99%，可证明确实在跑 2 倍内部分辨率。

另外两个坑：
- 该机 RetroArch 的日志目录要先 `mkdir` 并 `chown 10142:1078`，`log_verbosity` 默认 false 时干脆不写文件。
- 设备时钟比主机慢约 40 分钟；用 `/proc/<pid>/stat` 的 starttime 加 `/proc/uptime` 才能判断某次游戏是不是在改配置之前启动的（前两次「不生效」就是改了配置但游戏进程更早启动）。

## 坑：右摇杆 X 轴卡死在 -1800（2026-11-20）

现象：进游戏正常，**按一下方向键之后**角色/菜单开始自己往一个方向跑，越不理它越明显。

排查过程（全部可复现）：
1. `getevent -lt` 抓全量事件 → 内核里十字键按下/松开都正常（`ABS_HAT0X 1` → `0`，约 110 ms），按键没有卡住。
2. `dumpsys input` 看设备状态 → `retrogame_joypad` 的 `ABS_Z = -1800`（满量程 ±1800），其余轴都是 0。
3. 让用户按遍所有键抓 120 条事件 → A/B/X/Y、L1/R1/L2/R2、L3/R3、Select/Start、十字键四向、左摇杆四向全部成对正常；
   **右摇杆 X 轴（ABS_Z）推一次左之后一直停在 -1800，不再回中，推右也不响应**。右摇杆 Y 轴（ABS_RZ）正常。
4. 关掉 RetroArch 后 XMB 两张截图完全一致 → 系统界面不会被这条轴带跑，问题只在 RetroArch / 核心层。

结论：右摇杆 X 通道是硬件或驱动侧故障，不是按键映射错误。

绕过办法（已写入设备）：
- `/storage/emulated/0/Android/data/com.retroarch.aarch64/files/retroarch.cfg`
  - `input_player1_r_x_axis = "nul"`、`input_player1_r_y_axis = "nul"`（切断右摇杆）
  - `input_player1_analog_dpad_mode = "0"`（不再把左摇杆当十字键，这是唯一会把轴值变成方向指令的开关）
  - `input_analog_deadzone = "0.150000"`
  - `config_save_on_exit = "false"`  ← **关键**：默认 true 时，每次退出 RetroArch 都会用内存里的旧配置把 retroarch.cfg 整个覆盖，手改的内容经常白改。

代价：N64 的 C 左/C 右（右摇杆 X 轴）不可用；C 上/C 下走 ABS_RZ，仍然可用。

## N64 2 倍内部分辨率的正确改法（2026-11-20）

RetroArch 1.22 在这台机器上读的核心选项是**按核心**的那一份：

    /storage/emulated/0/RetroArch/config/Mupen64Plus-Next/Mupen64Plus-Next.opt

改里面的 `mupen64plus-EnableNativeResFactor = "2"` 才有效。
`Android/data/com.retroarch.aarch64/files/retroarch-core-options.cfg` 这份全局文件会被上者盖掉，改了没用。

自证方法：
- 开 `log_verbosity = "true"` 后启动，日志在 `Android/data/com.retroarch.aarch64/files/logs/retroarch.log`；
  核心要不到值的选项会打印 `GET_VARIABLE: <key> - Invalid value.`，改对文件后该行消失。
- GPU 占用 A/B：`/sys/class/devfreq/fde60000.gpu/load`。同场景下 factor=0 约 46–63%，factor=2 约 92–99%。

## v12 镜像（2026-11-27）

### 内容变化

1. **N64 提速**：Mupen64Plus-Next（GLideN64）在 RK3566 上最高只有 52 帧（超频 1992 MHz），
   换成 **ParaLLEl N64 + Rice 插件 + HLE RSP** 后同频率下达到 **58.76 帧**。
   实测对照（城堡外同一场景）：48.87（1800）/ 51.58（1992）/ 58.76（ParaLLEl+Rice@1800）。
2. **PSX 增强分辨率**：PCSX-ReARMed 打开 `neon_enhancement_enable` 与 `no_main`，
   日志几何从 256x240 变为 512x480/1024x480，月下 59.80 帧。
3. 之前已固化的：开箱进 XMB、首次开机精简、SD 卡 ROM 自动挂载（六系统）、
   扩展名白名单、双档电源（默认 balance）、菜单热键 Select+Start、菜单 A/B 互换。

### 实现方式（重要）

- 核心以 `/system/etc/retroarch-cores/parallel_n64_libretro_android.so` 随镜像分发，
  由 `nano-lite-trim.sh` 第 6 节在**首次开机**安装到
  `/data/data/com.retroarch.aarch64/cores/`，并把 `mupen64plus_next_gles3` 顶替（原核心存 `.orig`）。
- 用标记文件 `/data/local/tmp/.ra-tuned` 守卫，只执行一次，之后尊重用户自己改的设置。
- 为什么顶替而不是改映射：nano 的 N64 启动项写在
  `/system/etc/nano_xmb/daijishou/Nintendo64.json`，但 nano 在开机时就把系统定义读进内存，
  运行期改文件无效；而重刷时该 JSON 位于只读分区，改它需要额外处理。

### 验证

- `m -j10 systemimage` 成功，FAILED=0，system.img 3,952,672,768 B
- 镜像内确认存在 `etc/retroarch-cores/parallel_n64_libretro_android.so`、`bin/perf-mode.sh`
- `make_super.sh` + `img2simg` → super_v12.sparse.img 4,160,297,988 B
- `make_rkfw.ps1` → update_v12_rkfw.img 4,161,212,970 B，`RKImageMaker -unpack` 通过
- 分片三份并校验：SHA256SUMS.parts 全部 OK
- 整包 sha256 = 9f7b6a37d8c07e5fb631df8fabe3c7eaa3bf76e713759673676d98391a6d5882

## 坑：点马里奥进了大乱斗（2026-11-27）

现象：从 XMB 选「超级马力欧64」，实际加载的是「任天堂明星大乱斗」。

定位：
- RetroArch 日志 `[Content] Loading content file:` 明确记录了加载的是大乱斗 zip
- `/data/system/nano_qr_rom.txt` 里存的也是大乱斗路径
- `/data/system/nano_xmb_recent.list` 第一项是大乱斗、第三项才是马里奥

结论：nano 的「最近玩过 / Quick Resume」在每次启动时把条目置顶，但取条目仍用旧位置，
导致索引错位。清空 `nano_xmb_recent.list` 与 `nano_qr_rom.txt` 后重启，列表重建、启动正确。

注意：上游 GammaOS v1.4.3 的变更里写了 "the Quick Resume loop is gone"，
说明这是官方已知问题；我们的树（2026-10-26）比 v1.4.4 还新，仍复现，
疑与我们用 bind mount 把卡上目录挂到 /data/media/0/ROMs 有关（改变列表顺序与时间戳）。

## v15 镜像（2026-11-28）

### 做法

整树切到上游 `f7162da`（2026-11-27），再把自己的补丁贴回：

1. `git checkout f7162da`，`lineage_arm64_bvN.mk` 的 29 行增量用 `git apply --3way` 贴回（PATCH_OK）
2. 上游把 `frameworks/base/cmds/gammaos-nano` 改成了**私有子模块**，公开仓库里只剩空指针；
   从旧提交 `fb4ecbf` 恢复内联源码（200 个文件）
3. 新树收紧了模块可见性，编 nano 报
   `depends on //external/zstd:libzstd which is not visible`，
   在 `external/zstd/Android.bp` 的 visibility 加上 `//frameworks/base/cmds/gammaos-nano` 后通过
4. `gammaos-net` 的时钟修复（`ec4431b`）单独取回

### 验证

- `m -j10 systemimage` 成功，FAILED=0，system.img 3,899,969,536 B
- 镜像内确认：`bin/gammaos-nano` 6,913,536 B、`bin/nano-lite-trim.sh`、
  `bin/nano-cardroms.sh`、`bin/perf-mode.sh`、`etc/retroarch-cores/parallel_n64_libretro_android.so`、
  `etc/RetroArch_aarch64.apk` 183,956,821 B、`etc/retroarch.tar.zst` 375,959,526 B、
  两个 init rc 文件
- super_v15.sparse.img 4,107,717,628 B；update_v15_rkfw.img 4,108,632,650 B，
  `RKImageMaker -unpack` 通过
- 分片 1572864000 / 1572864000 / 962904650，GitHub 端 sha256 与本地一致
- **未实机验证**，以 pre-release 发布：https://github.com/i6941/rg353v-gammaos-lite/releases/tag/v15

## 上游私有化的三个证据（2026-11-28）

1. `git submodule update` 在 `gammaos-nano` 上卡死 1 小时 37 分，`.git/modules` 始终 128K，
   连接 CLOSE-WAIT
2. `codeload.github.com/TheGammaSqueeze/gammaos-nano/tar.gz/<sha>` 五次全部返回 14 字节
3. `gh api repos/TheGammaSqueeze/gammaos-nano` → 404（本账号无权限）

公开仓库 `GammaOSNextDistribution-14` 仍在，但 `f7162da` 起 nano 与四个 `*-nano` 模拟器
都是空子模块，**整树已不能独立构建**。

## V16 方向：从「编译源码」转为「移植二进制」

依据是 llj503 的 `GammaOSNext-PokectAis` —— 他不编译，用官方预编译镜像做底，
用 debugfs/mtools 往里塞文件（本地 OTA、核心按大小比对刷新、分区空隙回收都值得吸收）。

源码证据（决定移植可行性的关键）：

- `NanoMenuDrm.cpp`：`property_get_int32("persist.gammaos.nano.drm_displays", 1)`
  屏幕数量是**属性**，默认 1，双屏机型设 2；nano 用 DRM 枚举实际连接器并带超时降级
  → 双屏机型的二进制到单屏设备上会按 1 屏走
- 源码里 SoC 名字共 51 处，但都是零散适配（Allwinner 编解码器名、HDMI 音频开关、开机音效设备名），
  没有按 SoC 分支的核心逻辑
- 结论：最佳源是 **RG DS v1.4.4**（同为 RK3566、同为 640×480），屏幕数量差异可由属性化解

候选包体积：RG DS Lite 2.1+0.67 GB；GKD 350H Ultra 1.98 GB；MagicX Zero 40 2.1+1.9 GB

## nano 的六套主题（可用而不改架构）

`Settings > Theme Settings > Home Theme`：GammaOS（现代磁贴）、GammaOS XMB（PS3 风，当前默认）、
DSi Menu、Minima（NextUI 式极简）、Custom / ES-DE（支持 ES-DE 主题生态）、3DS Menu。
换主题不影响 DRM 直绘与性能。

## N64 高清纹理排查（2026-12-03）

- 结论写在 `docs/N64_HIRES.md`：核心 md5 相同、真正生效的选项文件是
  `RetroArch/config/ParaLLEl N64/ParaLLEl N64.opt`（用 `cpucore` 探针实测确认），
  核心数据目录是 `RetroArch/system/ParallelN64/`，纹理包与 `.hts` 必须放这里的
  `hires_texture/` 和 `cache/`。
- 已装：时之笛社区重制 v7（811 MB，4251 文件）、马里奥 64 Reloaded PNG HD（282 MB，2993 文件）；
  另有一份 4.9 GB 的 SM64 4K `.hts` 在 `ParallelN64/cache`。
- 在「插件 gliden64 + txHiresEnable=True + 路径正确 + AltCRC=True」全部成立的条件下，
  无人值守启动 3 分钟仍无加载迹象（RSS 稳定约 400 MB，未生成新缓存）。
- 剩余唯一变量：卡上时之笛/马里奥 64 均为汉化改版 ROM，与按原版 CRC 制作的纹理包不匹配；
  需要原版（美版/日版）ROM 才能终审。
- 新增工具：`scripts/test_hires_pack.sh`、`scripts/n64_hires_state.sh`、`scripts/n64_opt_probe.sh`。

## 显示增强三项（2026-12-03）

1. **PSP 2x**：`/storage/emulated/0/PSP/SYSTEM/ppsspp.ini` 的 `InternalResolution` 1 → 2（备份 `.bak-20261203`）。显卡后端仍是 Vulkan，缓冲渲染未改。
2. **NDS**：DraStic 的 `_Hires3D` 本来就是开着的；把 `_UseLowResTextures` 由 true 改为 false（`/data/data/com.dsemu.drastic/shared_prefs/_Dra$t1c_Pref$_.xml`），并打开 `_ShowFPS`。
3. **2D 主机 xBRZ**：给 Nestopia / Snes9x / Snes9x 2010 / Gambatte / mGBA / Genesis Plus GX / PicoDrive / Gearsystem / SMS Plus GX / gpSP 各写一份
   `RetroArch/config/<核心>/<核心>.glslp`（绝对路径指向 `shaders_glsl/xbrz/shaders/xbrz-freescale.glsl`），并把该核心的 `video_driver` 设为 `gl`。

**关键机制（踩坑记录）**：RetroArch 的每核心着色器不是靠 `.cfg` 里的 `video_shader` 生效的，
而是自动加载 `config/<核心>/<核心>.glslp`（日志会出现 `[Shaders] Specific shader preset found at ...`）。
写进 `.cfg` 的 `video_shader` 实测无效（日志只显示 `Loading stock shader`）。
`.glslp` 里的 shader 路径要用绝对路径，否则相对路径会相对该预设目录解析而找不到文件。
