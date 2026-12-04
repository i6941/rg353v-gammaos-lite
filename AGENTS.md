# RG353V · Android 14 (GammaOS Next) 构建项目

## 目标
在 Anbernic RG353V（RK3566）上跑 GammaOS Next（Android 14 / LineageOS 21）系统，
带 GammaOS 的 framework 补丁（长按电源浮层、退出游戏回 XMB），先只在 SD 卡验证，不写 eMMC。

## 关键路径
| 用途 | 路径 |
|---|---|
| 源码树（WSL，27 GB） | 待建：本机 WSL 内 `~/aosp/gammaos14`（Windows 侧下载缓存 `D:\rg353v\src`） |
| Beta3 固件（RKFW，3.6 GB） | `D:\rg353v\img\GammaOS_Core_Beta3_RG_353.img`（SHA256 `2C417C69…BC93`，2026-11-09 校验通过） |
| Beta3 解出的 super | `E:\rg353v\img\old\super_beta3.img`（3,451,142,144 B，2026-12-01 从 D 盘移到归档盘） |
| 打包用 loader | `work/boot_loader.bin`（官方 Beta3 的 `boot.bin`，453,056 B，RKDevTool 只认这一个） |
| 打包用 parameter | `work/parameter.txt`（Beta3 的 parameter，纯文本；不能是原始 PARM blob） |
| 当前发布镜像 | `work/update_v15_20261201_rkfw.img`（4,108,632,650 B）；旧版 v11/v14 也留了一份在本目录 |
| Beta3 小分区 | `work/beta3/`（8 个分区，哈希与交接清单全匹配） |
| SD 启动参考镜像 | `D:\rg353v\img\dArkOS_RG353v_trixie_08282026.img` |

## 脚本索引（scripts/）
| 脚本 | 用途 | 用法 |
|---|---|---|
| `fetch_sources.sh` | 直连克隆 Distribution-14（depth=1，5 次重试，校验 build/ 与 frameworks/） | `bash scripts/fetch_sources.sh` |
| `fetch_tree_incremental.sh` | 网络差时的增量方案（tree:0 + sparse-checkout） | `bash scripts/fetch_tree_incremental.sh` |
| `fetch_checkout_dirs.sh` | 增量方案配套：逐目录 checkout、可续传 | `bash scripts/fetch_checkout_dirs.sh` |
| `rkfw_probe.py` | 探测 RKFW/RKAF 结构 | `python3 scripts/rkfw_probe.py fw.img` |
| `rkfw_extract.py` | 列出/提取 RKFW 内分区（已在 Beta3 上验证） | `python3 scripts/rkfw_extract.py fw.img --list` / `--extract work/beta3` |
| `extract_nano.sh` | 从官方/社区镜像抽 `gammaos-nano` 并体检：支持 .7z（含密码）、.xz、RKFW、整盘 GPT 镜像；输出大小/sha256/依赖库/属性数 | `bash scripts/extract_nano.sh <镜像> <工作目录> [7z密码]` |
| `test_hires_pack.sh` | 设备端无界面启动 N64 ROM，采样 RSS / 新生成的 `.hts` 缓存 / 内存 / 日志，判断高清纹理包是否真被加载 | `adb shell "sh /data/local/tmp/test_hires_pack.sh '<ROM>' '<pack目录>' [时长] [核心名]"` |
| `n64_hires_state.sh` | 设备端只读体检：列出两个 N64 核心、两套 `.opt` 的插件与纹理开关、纹理包/缓存目录、日志里的 hires 行、nano 的 N64 配置位置 | `adb shell sh /data/local/tmp/n64_hires_state.sh` |
| `n64_opt_probe.sh` | 验证某个核心选项是否真被 RetroArch 读取：改 key→无人值守启动→抓日志里指定行→自动还原；用于判断 `.opt` 还是全局 `retroarch-core-options.cfg` 生效 | `adb shell "sh /data/local/tmp/n64_opt_probe.sh '<opt文件>' '<ROM>' '<key>' '<value>' '<日志正则>' [核心] [等待秒]"` |
| `rom_inventory.sh` | 设备端 ROM 库存盘点：各系统文件数、PSP/NDS 目录内容、其它可能的 ROM 位置 | `adb shell sh /data/local/tmp/rom_inventory.sh` |
| `nas_emuelec_inventory.sh` | 在飞牛上只读挂载 EmuELEC/MuOS 整卡镜像并盘点各系统 ROM 数量，结束自动卸载、释放 loop；给第二个参数（系统名）则列出该目录的文件与子目录体积 | `ssh hermes-nas 'bash /tmp/nas_emuelec_inventory.sh <镜像> [系统]'` |
| `nas_export_roms.sh` | 在飞牛上只读挂载整卡镜像并按相对路径导出成 tar，结束自动卸载 | `ssh hermes-nas 'bash /tmp/nas_export_roms.sh <镜像> <输出tar> <相对路径...>'` |
| `flatten_and_push_roms.ps1` | 把解包后的 ROM 按系统平铺（Move-Item 不占额外空间），再用 adb 推到设备卡；只搬指定扩展名 | `powershell -File scripts/flatten_and_push_roms.ps1 -Source <目录> -Device <序列号> -TargetRoot <卡根> -Systems 'fbneo,psx'` |
| `nas_push_systems.sh` | 在飞牛上把已挂载镜像的系统目录用 `adb push --sync` 直接推到设备卡；支持 `源:目标` 目录映射 | `ssh hermes-nas 'bash /tmp/nas_push_systems.sh <镜像挂载点> <卡根> sfc famicom gba n64 megadrive:genesis'` |
| `nas_push_tar.sh` | 同上但改用「NAS 打包 tar → 推单文件 → 设备端解包」，绕开 exFAT 上 adb 逐文件 `fchown` 失败与小文件开销 | `ssh hermes-nas 'bash /tmp/nas_push_tar.sh <镜像挂载点> <卡根> sfc famicom gba n64'` |
| `nas_install_apks.sh` | 在飞牛上把 APK 逐个 `adb install -r` 到设备并打印结果；失败会显示 ABIs 之类原因 | `ssh hermes-nas 'bash /tmp/nas_install_apks.sh <APK目录> <文件名1> [文件名2 ...]'` |
| `fdt_dump.py` / `scan_fdt.py` | DTB 解析与镜像内 DTB 扫描（排查设备树差异，如摇杆 ADC 调参） | `python3 scripts/fdt_dump.py x.dtb joypad` / `python3 scripts/scan_fdt.py img outdir` |
| `split-assets.sh` | 把大镜像切成 <2GB 分片并生成 SHA256SUMS 与合并脚本（发 Release 用） | `bash scripts/split-assets.sh <文件> [输出目录] [单片大小]` |
| `check-remote-opencode.ps1` | 检测另一台机器的 OpenCode 服务（Basic auth，不打印密码） | `./scripts/check-remote-opencode.ps1 -Url http://<zt-ip>:4096` |
| `probe-ports.ps1` | 测对端 ZeroTier 主机若干端口是否开放（判断能否直连取文件） | `powershell -File scripts/probe-ports.ps1 -Target 192.168.191.136` |
| `verify_source_tree.sh` | 源码包校验：gzip 完整性、目录结构、GammaOS 补丁是否 apply | `bash scripts/verify_source_tree.sh [tar] [目录]` |
| `build_system.sh` | 编 system.img（ccache + lunch lineage_arm64_bvN + m systemimage，日志落盘） | `bash scripts/build_system.sh [源码目录] [并行度]` |
| `watch_download.sh` | 看门狗：等下载结束→gzip 校验→不完整则从头重下（最多 N 次），结束打印 DOWNLOAD_OK/FAILED | `bash scripts/watch_download.sh [tar] [尝试次数]` |
| `wait_download.sh` | 只观察不干预：等文件停止增长→gzip 校验，打印 DOWNLOAD_STOPPED / GZIP_OK / GZIP_FAIL | `bash scripts/wait_download.sh [tar]` |
| `fetch_by_file.sh` | 按文件下载整棵树（raw.githubusercontent 支持 Range，可续传、可并行、逐文件核对大小） | `bash scripts/fetch_by_file.sh files.txt <目标> <commit> [并行]` |
| `fetch_sparse_batches.sh` | 分块拉取单仓大树：按顶层目录分批 `git sparse-checkout add` + `checkout`，单块失败自动重试 | `bash scripts/fetch_sparse_batches.sh <仓库目录> [分支]` |
| `verify_worktree.sh` | 校验 sparse 工作树完整（顶层条目齐全、git status 干净） | `bash scripts/verify_worktree.sh <repo>` |
| `make_super.sh` | 用自编 system + Beta3 分区重组 super（参数取自 lpdump） | `bash scripts/make_super.sh <system.img> <beta3目录> <输出> [device-size]` |
| `make_sd_image.sh` | 拼 SD 卡 raw 镜像：GPT + idbloader@LBA64 + 各分区 dd 写入 | `bash scripts/make_sd_image.sh <beta3目录> <super.img> <输出> [总扇区]` |
| `make_gpt.py` | 精确写 GPT（不受 sgdisk 2048 扇区对齐限制），供 make_sd_image.sh 调用 | `python3 scripts/make_gpt.py <镜像> <总扇区>` |
| `tree_stats.py` | 统计 `git ls-tree -r -l` 清单的文件数、总字节与最大文件 | `python3 scripts/tree_stats.py files.txt [topN]` |
| `scan_super_ext4.py` | 扫 raw super 里的 ext4 分区（lpdump 不可用时的近似手段，仅辅助） | `python3 scripts/scan_super_ext4.py super.raw.img` |
| `net_probe.ps1` | 探测 AI 服务/GitHub/Google 的 DNS、TCP、TLS、HTTP 与下载速度（可选直连或代理） | `pwsh -File scripts/net_probe.ps1 [-NoProxy]` |
| `wsl_net_probe.sh` | 在 WSL 里测 GitHub/Google 下载速度（直连 vs 宿主代理） | `bash scripts/wsl_net_probe.sh [端口]` |
| `clone_gammaos.sh` | 早期试探版（blob 过滤），保留备查 | 同上 |
| `wsl_probe_proxy.sh` | 探测 WSL→宿主 Clash 代理（仅旧机器） | `bash scripts/wsl_probe_proxy.sh` |
| `wsl_speedtest.sh` | 代理带宽测试（仅旧机器） | `bash scripts/wsl_speedtest.sh` |

## 交接
- 交接主文档：`docs/HANDOFF.md`
- 新机器启动提示词：`docs/PROMPT.md`
- 双机互通（模式 B 信箱）：`docs/AGENTBUS.md`，服务在 `tools/agentbus/`（零依赖 Node，MCP over HTTP）
- 公司主机部署提示词：`docs/AGENTBUS_DEPLOY_PROMPT.md`
- Outline：`AgentBus 双机互通：方案评审与 Windows 部署（2026-11-08）`，https://wiki.nas.694100.xyz:8843/doc/agentbus-windows-2026-11-08-AJmkxwSck2
- 远程直连（模式 A）：`docs/REMOTE_OPENCODE.md`
- Outline 文档：`RG353V · Android 14 GammaOS Next 构建交接（2026-11-08）`，https://wiki.nas.694100.xyz:8843/doc/rg353v-android-14-gammaos-next-2026-11-08-DGJQOqj4uM
- 交接包：`export/rg353v-a14-handoff-20261108.zip`（17.9 MB，含脚本、文档、work/beta3 小分区）

WSL 里执行 Windows 侧脚本路径：`bash /mnt/d/workspace/353v/scripts/<name>.sh`。
注意：从 PowerShell 调 `wsl bash -lc '...'` 时 `$()` 会被 PowerShell 先解析，复杂命令一律写成脚本文件再执行。

## 硬约束
1. 不写 eMMC；只做 SD 卡镜像，需要写 eMMC 前必须先问。
2. 设备重启前先告知（当前设备在跑 DSU 的 LOS21 GSI）。
3. 不改 `tools/` 下的原始固件，解包产物放 `work/`。
