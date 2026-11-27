# GammaOS Next Lite · RG353V (RK3566) — 自建 A14 SD 镜像

本目录是「用官方源码树自建 GammaOS Next Lite（Android 14）SD 卡镜像」的可复现材料与说明。
成品镜像不放进仓库（64 GB raw），只放构建脚本、配置补丁与踩坑记录。

## 产物

| 文件 | 大小 | 说明 |
|---|---|---|
| `sd64_v4.img` | 64,021,856,256 B | 写卡用（按 64 GB 卡生成，userdata 51.9 GiB，开机自动铺满） |
| `super_new4.img` | 5,689,573,376 B | 重组后的 super（自编 system + Beta3 vendor） |

校验值（前 100 MB SHA256）：`bd905d0c…610d25a0`

## 这套镜像是什么

- 系统：LineageOS 21 / Android 14，`ro.build.version.sdk=34`
- 来源：`TheGammaSqueeze/GammaOSNextDistribution-14`，`develop` 分支，提交 `fb4ecbf9ec`
- 构建目标：`lunch lineage_arm64_bvN-ap2a-userdebug`（`ap2a` 来自 `vendor/lineage/vars/aosp_target_release`）
- vendor / boot / dtbo / vbmeta / recovery：沿用 GammaOS Core **Beta3**（Android 13，API 33）
- 为什么叫 Lite：`vendor/lineage/build/core/main_version.mk` 第 17 行定义
  `lite = everything else (bvN, bvS, bfN...), branded "GammaOS Next Lite"`；本仓库只有 treble 清单，
  没有 RG353V 的 device tree，所以只能出通用 GSI 型镜像。

## 相对上游的两处定制

1. `device/phh/treble/lineage_arm64_bvN.mk`（见 `0001-gammaos-lite-defaults.patch`）
   - `PRODUCT_SYSTEM_PROPERTIES += persist.bootanim.skip_nano=0`
     → 开箱即进 GammaOS 游戏壳。**注意**：上游用 `PRODUCT_PROPERTY_OVERRIDES` 在 AOSP14/Soong 下不生效，
     必须用 `PRODUCT_SYSTEM_PROPERTIES`，否则开机落到 Launcher3。
   - `PRODUCT_COPY_FILES` 安装 `nano-lite-trim.sh/.rc`
2. `device/phh/treble/nano-lite-trim.{sh,rc}`（见 `files/`）
   - 首次开机（`sys.boot_completed=1`）关闭动画、关闭 Wi-Fi/蓝牙、禁用 7 个无用包，日志写
     `/data/local/tmp/lite-trim.log`
   - `on post-fs-data` 再设一次 `persist.bootanim.skip_nano=0`（双保险）
   - `on property:init.svc.gammaos-nano=running → stop surfaceflinger`，省约 21 MB 并避免 DRM 争用；
     `=stopped → start surfaceflinger` 兜底防黑屏

## 构建步骤（简要）

```bash
# 1) 源码（不要用 git clone 拉 27 GB 单包，会反复失败且不能续传）
git clone --depth 1 --filter=blob:none --no-checkout \
  https://github.com/TheGammaSqueeze/GammaOSNextDistribution-14.git tree
cd tree
# 分块签出（单块失败可重试；见 scripts/fetch_sparse_batches.sh）
git sparse-checkout add <顶层目录...>
git checkout develop

# 2) 应用本目录的补丁与文件
git apply ../0001-gammaos-lite-defaults.patch
cp ../files/nano-lite-trim.* device/phh/treble/

# 3) 编译
export USE_CCACHE=1 CCACHE_DIR=~/.ccache OVERRIDE_PRODUCT_COMPRESSED_APEX=false
source build/envsetup.sh && source vendor/lineage/vars/aosp_target_release
lunch lineage_arm64_bvN-ap2a-userdebug
m -j10 systemimage        # 产物 out/target/product/tdgsi_arm64_ab/system.img

# 4) 重组 super（脚本见 scripts/make_super.sh）
#    分组 rockchip_dynamic_partitions、metadata v10.0、slot count 2、max size 65536
#    设备大小 5,689,573,376 B（Beta3 parameter.txt 的 super 分区容量）

# 5) 生成 SD 镜像（scripts/make_sd_image.sh + scripts/make_gpt.py）
#    布局：LBA64 idbloader / uboot@16384 / resource@24576 / misc@32768 / dtbo@40960 /
#          vbmeta@49152 / boot@51200 / recovery@152652 / backup@349260 / cache@1135692 /
#          metadata@1922124 / baseparameter@1954892 / super@1956940 / swap@13069388 / userdata@16215116
```

## 刷写

### 方式 A：SD 卡（整盘 raw 镜像）

1. 用 Rufus，**DD 模式**（不是 ISO 模式），目标确认是 TF 卡；
2. 镜像为按卡容量生成的全尺寸 raw，写入后 userdata 直接是 51.9 GiB，开机自动格式化；
3. 或用 `dd if=sd64_v4.img of=/dev/sdX bs=4M status=progress conv=fsync`。

### 方式 B：eMMC（RKFW + RKDevTool）

1. 设备进入 **Loader/MASKROM**：`adb shell reboot loader`，或按住音量键上电；
2. Windows 安装 Rockchip 驱动：`RKDevTool_Release_v2.96\Driver\DriverAssitant_v5.0`（或 `pnputil /add-driver rockusb.inf /install`）；
3. 打开 `RKDevTool.exe`，确认底部显示 `Found One MASKROM Device`；
4. 「Firmware」选择 RKFW 包 → 「Upgrade」，写入约 4.15 GB。

**三个必须照做的坑（都实测踩过）**：

| 坑 | 现象 | 正确做法 |
|---|---|---|
| loader 用错 | `wrong hash of loader`（自检 `-unpack` 也会失败） | 用官方 Beta3 包内 `boot.bin`（453,056 B），**不要**用 RKDevTool 自带的 457,152 B，也不要用固件解出的 `bootloader.img`（454,656 B） |
| 芯片代号 | `Check Chip Fail` | `rkImageMaker` 必须用 **`-RK3568`**（RK3566 设备也用这个代号） |
| 满包含 boot | `boot partition is not enough` | `boot.img` 是 101,452 扇区，比 parameter 的 `0x18c4b`(101,451) 多 1 扇区；打包时只放 loader+parameter+super，不写 boot |

## Release 资产（大文件切分）

GitHub Release 单文件上限 2 GB，刷机包 4.15 GB 需切分。仓库提供 `scripts/split-assets.sh`：

```bash
bash scripts/split-assets.sh work/update_v9_rkfw.img release-assets 1500M
```

产出 `*.part000/001/002`、`SHA256SUMS.parts`、`join-*.bat`（Windows 双击合并）、`join-*.sh`（Linux）。
用户下载全部分片后合并，再用 `sha256sum -c` 校验，即可得到完整 RKFW。

SD 卡 raw 镜像（64 GB）**不建议放 Release**，改为按本 README 的构建章节自行生成。


## 外置 SD 卡的 ROM（EASYROMS）自动接入

镜像内置了 `nano-cardroms.sh`（init 服务，在 `sys.boot_completed=1` 触发），开机自动：

1. 等 `/dev/block/mmcblk1` 出现 → `blockdev --rereadpt`（热插拔后内核不扫描分区，必须手动重读）
2. 挂载第 5 分区（exFAT，卷标 `EASYROMS`）到 `/mnt/roms`（只读）
3. 按目录映射 bind 到 nano 的 ROM 目录：`famicom→nes`、`sfc→snes`、`gba→gba`、`megadrive→genesis`、`n64→n64`、`psx→psx`
4. 用 `/system/etc/nano-cardroms/nano_systems.json` 模板补齐扩展名白名单（`.zip/.7z/.chd/.pbp/...`），仅在用户配置缺失或不含 `.zip` 时覆盖
5. `setprop ctl.restart gammaos-nano` 让游戏壳重新扫描

日志：`/data/local/tmp/cardroms.log`。脚本全幂等：卡不在、已挂载都会安全跳过。

> dArkOS 的 `fstab` 本来就把 `/dev/mmcblk1p5` 挂到 `/roms` 且类型是 exFAT，所以这张卡天然可以双系统共用一份 ROM，无需重排分区。

## 已知风险 / 限制（务必阅读）

- **仅适用于已解锁 bootloader 的设备**。`vbmeta` 仍是 Beta3（A13）的签名，与本镜像的 system 哈希不匹配；
  能启动是因为设备处于 `verifiedbootstate=orange` / `flash.locked=0`。锁定的机器刷入会启动失败。
- `recovery` 分区是 Beta3 的 A13 recovery，与 A14 系统不配套，进恢复模式大概率不可用。
- 内核来自 Beta3（Linux 5.10 / A13），未与 A14 适配；短时间使用正常，长时间高负载稳定性未验证。
- 未验证项：进游戏→浮层→退出回 XMB（`app_launched`）、长时间游戏、休眠唤醒、耳机检测等外设细节。

## 踩坑清单（省时间）

| 坑 | 现象 | 处理 |
|---|---|---|
| codeload tar 包 | 5–7 GB 处截断，且不支持 Range 无法续传 | 改用 blobless clone + 分块 sparse-checkout |
| `git sparse-checkout` | `too many open files`，看起来像卡死 | `ulimit -n 65536` + `lfs.concurrenttransfers 16` |
| `lpmake -p` | `image greater than its size` | size 参数是**字节**，不是扇区 |
| GPT 手写 | `sgdisk` 报 `Invalid partition data!` | 保护性 MBR 的分区记录必须在偏移 **446**（不是 440） |
| `boot.img` | 比 parameter 的 `0x18c4b`(101451) 多 1 扇区 | boot 分区给 101452，recovery 起点后移到 152652 |
| `userdata` 起点 | 与 swap 重叠 | 应为 `0xf76c4b` = 16,215,115 = swap 结束处 |
| `PRODUCT_PROPERTY_OVERRIDES` | build.prop 里没有该属性 | AOSP14/Soong 改用 `PRODUCT_SYSTEM_PROPERTIES` |
| `debugfs` | `Filesystem not open` | 镜像带 `shared_blocks`，e2fsprogs 打不开；用 `dumpe2fs -h` / `e2fsck -n` 验证 |

## 来源与致谢

- 系统与补丁：`TheGammaSqueeze/GammaOSNextDistribution-14`（提交 `fb4ecbf9ec`）
- vendor/boot：GammaOS Core Beta3（TheGammaSqueeze）
- 本仓库只包含构建脚本、配置补丁与说明，不包含上游源码或厂商二进制。
