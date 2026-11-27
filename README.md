# RG353V · GammaOS Next Lite

**English TL;DR** — A self-built, tuned Android 14 image for the Anbernic RG353V (RK3566), based on GammaOS Next (LineageOS 21 GSI) plus the device partitions from GammaOS Core Beta3. Ships ParaLLEl N64 + Rice for near-full-speed N64, PCSX-ReARMed with enhanced resolution for PSX, automatic SD-card ROM mounting, and a two-mode CPU governor script. Build scripts and patches live here; the flashable image is in [Releases](../../releases).

---

## 这是什么

在 Anbernic RG353V（RK3566 / 4×Cortex-A55 / Mali-G52 / 2 GB）上跑 Android 14 的自编译镜像：

- 系统层：GammaOS Next 的 `Distribution-14`（LineageOS 21，GSI arm64 bvN，SDK 34）自编译
- 设备层：沿用 GammaOS Core Beta3 的 vendor / odm / product / boot 等分区
- 上层：GammaOS 的 `gammaos-nano` 游戏壳（XMB 前端），直接调 libretro 核心

本仓库只放**脚本、补丁与文档**，镜像本身作为 Release 资产分发（分段，每段 < 2 GB）。

## 特性

| 项目 | 说明 |
|---|---|
| 开箱进 XMB | 首次开机自动精简系统包、关闭动画与无线、设置 IO/内存策略 |
| SD 卡 ROM 自动挂载 | 卡上 `n64`/`nes`/`snes`/`gba`/`md`/`psx` 目录自动绑定到 `/data/media/0/ROMs`，XMB 直接可见 |
| N64 | **ParaLLEl N64 + Rice 插件 + HLE RSP**，1800 MHz 下实测 58.8 fps（Mupen64Plus-Next/GLideN64 同条件只有 48.9） |
| PSX | PCSX-ReARMed 开启增强分辨率（内部 512×480/1024×480），月下 59.8 fps |
| 电源双档 | `perf-mode.sh balance`（schedutil + 1800 MHz，默认）/ `perf`（performance + 1992 MHz） |
| 菜单热键 | Select + Start 呼出 RetroArch 菜单；菜单内 A 确认、B 返回 |
| 720p 输出 | 支持 type-C 转 HDMI 外接（480p/720p 实测可用） |

## 安装

1. 下载 Release 里的分段文件，用仓库内的 `join-*.bat`（Windows）或 `join-*.sh`（Linux/macOS）合并，并核对 `SHA256SUMS.parts`
2. 关机，按住音量减插 USB 进 Loader 模式，打开 RKDevTool
3. 「Firmware」选择合并出来的 `.img`，「Upgrade」

**三个必踩的坑（都实测过）**：

- RKFW 的 loader 必须用官方 Beta3 包里的 `boot.bin`（453,056 B）；RKDevTool 自带的 `MiniLoaderAll.bin` 会报 `Check Chip Fail`，从固件解出的 `bootloader.img` 会报 `wrong hash of loader`
- 芯片类型必须选 `RK3568`
- 打包只能用**精简包**（loader + parameter + super）。整包会在 `boot` 分区报 `boot partition is not enough to save image!`，因为 `boot.img` 是 101,452 扇区，而 parameter 里 `0x18c4b` 只有 101,451

## 从源码构建

```bash
# 1. 取源码（约 27 GB，建议 sparse）
bash scripts/fetch_sparse_batches.sh ~/aosp/tree develop

# 2. 打补丁（本仓库 patches/ 下的文件复制进 device/phh/treble/）
cp patches/* ~/aosp/tree/device/phh/treble/

# 3. 编译
bash scripts/build_system.sh ~/aosp/tree 10

# 4. 组 super、转 sparse、打 RKFW
bash scripts/make_super.sh out/target/product/tdgsi_arm64_ab/system.img <beta3分区目录> super.img
img2simg super.img super.sparse.img
pwsh scripts/make_rkfw.ps1 -Loader boot.bin -Parameter parameter.txt -Super super.sparse.img -Out update.img -Chip RK3568
```

## 已知问题

- **开机瞬间别碰摇杆**：摇杆中位是在开机时采样的，压着摇杆开机会让该轴整段会话偏到一端（表现为「方向自己乱动」），重启即恢复
- **nano 的「最近玩过」索引错位**：在 `cardroms` 绑定目录下偶发「点 A 游戏进了 B 游戏」。清空 `/data/system/nano_xmb_recent.list` 与 `/data/system/nano_qr_rom.txt` 后重启可恢复
- N64 的 C 左/C 右依赖右摇杆，若该轴异常请先重启
- 部分重负载 N64 游戏（Rogue Squadron、Conker）仍会掉到 30 fps 以下，这是 RK3566 的算力边界

## 仓库结构

```
scripts/    构建、打包、校验脚本（fetch / super / rkfw / split / fdt 解析等）
patches/    打进系统镜像的文件（nano 开机脚本、cardroms、双档电源、核心配置）
docs/       交接文档、构建日志、Beta3 分区参考
```

## 许可与声明

本仓库的脚本与补丁以 **Apache-2.0** 发布（见 `LICENSE`）。

镜像中同时包含 GammaOS Next（TheGammaSqueeze）、LineageOS/AOSP 以及 Anbernic 原厂固件的组件，其版权归各自所有者，遵循各自许可。本项目与上述任何一方均无隶属关系，镜像仅供个人在自己的设备上使用。
