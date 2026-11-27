# 构建日志（RG353V / GammaOS Next A14）

记录每一步的命令、报错、修复。倒序追加：最新在最上面。

## 2026-11-09 上午：WSL 就绪、源码下载策略定型

### WSL 卡点的真实原因与解法
- 现象：`wsl --import` 报 `HCS_E_SERVICE_NOT_AVAILABLE`。
- 根因：`vmcompute`（Hyper-V Host Compute Service）未安装，`VirtualMachinePlatform` 状态读数为 1（Disabled）。
  功能开关读数与「服务是否存在」不同步——`Microsoft-Hyper-V-All` 显示 Enabled 但缺 services 层。
- 过程：`wsl --install --no-distribution` 提权后长期无输出（`wsl --install` 不写 stdout，日志抓不到）、
  改用 GitHub Releases 的 `wsl.3.0.3.0.x64.msi`（350.5 MB，经 gh-proxy 35 秒下完）静默安装，`wsl --version` = 3.0.3.0。
- 后续 `Start-Process -Verb RunAs` 连续几次没有产生 `consent.exe`，提权请求被系统吞掉；
  结果用户手动重启一次后 `vmcompute` 变为 Running，**导入直接成功**。
- 结论：这类「服务缺失」问题重启即生效，不必反复尝试提权 DISM。

### Ubuntu 实例
- 镜像：`https://cloud-images.ubuntu.com/wsl/jammy/current/ubuntu-jammy-wsl-amd64-ubuntu22.04lts.rootfs.tar.gz`
  （341,130,963 B，实测 4.56 MB/s）。
- 导入：`wsl --import Ubuntu-22.04 D:\rg353v\wsl\Ubuntu-22.04 <rootfs> --version 2`（目录必须先存在，否则 `ERROR_PATH_NOT_FOUND`）。
- 实例内实测：Ubuntu 22.04.5 LTS、Python 3.10.12、10 CPU、23 GB 内存、根 955 GB 可用。
- 依赖：`openjdk 17.0.20.1`、`ccache 4.5.1` 已装，`apt-get` 报错计数 0。

### 源码下载：结论是「只能一次下完」
| 通道 | 速度 | Range | 结论 |
|---|---|---|---|
| codeload 直连 | 峰值 1 MB/s，平均 250–400 KB/s | **不支持**（`curl: (33)`） | 唯一可用；中断必须从零重来 |
| `gh-proxy.com` | 静态文件 10 MB/s | 不支持 | 生成类 tar 包在 ~51 MB 处被截断 |
| `ghproxy.net` / `gitmirror` / `mooyy` / `llkk` / `gitproxy.click` | — | — | 均不可用 |
| `git clone` 走 gh-proxy | 握手成功（`fb4ecbf9ec`） | — | pack 传输 0 字节，卡死 |

- 已丢弃两次中断的下载（1470.8 MB、91 MB），改为在 WSL 内 `nohup curl` 下载到 `/home/aosp/gammaos14.tar.gz`，
  避免 Windows 侧进程随服务重启被杀。
- 待办：下载完成后必须校验 tar 完整性（`tarfile` 全量扫描，曾用截断包检出 `EOFError`）。


## 2026-11-09 公司机（Work）接手：原料核对与下载启动

**机器**：AARON-M75Q，Windows 11 26300，Ryzen 5 PRO 4650GE（6 核 12 线程），32 GB 内存；
C 盘剩 105 GB、D 盘剩 900 GB；**无 WSL、无 Linux 发行版、无 Docker、无 JDK**。

### 交接完整性核对（对比 `export/rg353v-a14-handoff/SHA256SUMS.txt`）
- 打包文件 15/15 哈希匹配。
- `work/beta3/` 的 8 个分区**未随包携带**（原清单里 20 个 skipped 条目之一）。
- Beta3 固件、super、源码树按 MANIFEST 说明本来就不在包里。

### 关键发现：本机已有 Beta3 固件
- `D:\rg353v\img\GammaOS_Core_Beta3_RG_353.img`（3,615,197,770 B）SHA256 =
  `2c417c696dbae62485d1ce748eebc99621906a4c1f2fe4286c70e4890bd2bc93`，与 MANIFEST 一致 → **不需要从旧机器搬**。
- 同目录另有 `EMMC_GammaOS_Core_Beta3_RG_353.img`（3,599,931,978 B，eMMC 刷写版，不使用，硬约束不写 eMMC）
  和 `dArkOS_RG353v_trixie_08282026.img`（8,053,063,680 B，SD 启动布局参考）。

### 已完成的动作
1. `python scripts/rkfw_extract.py D:\rg353v\img\GammaOS_Core_Beta3_RG_353.img --list`
   → 分区表与文档 §2.4 完全一致（RKAF @ 0x6ea26）。
2. `--extract work/beta3 boot dtbo vbmeta uboot baseparameter misc parameter bootloader package-file`
   → 8 个分区哈希与清单**全部匹配**（`work-beta3: OK=8 DIFF=0 MISSING=0`）。
3. `--extract D:\rg353v\img super` → `super.img` 3,451,142,144 B（比 MANIFEST 记录的 3,451,136,356 B
   多 5,788 B，为分区尾部的对齐填充；头部校验 `magic=0xed26ff3a`、`total_blks=921600`、`blk_sz=4096`，与文档一致）。
   正式解包仍用 WSL 里的 `simg2img` / `lpunpack`。

### 网络与互通
- 本机 ZeroTier `192.168.191.146`，旧机器 `192.168.191.136`：ping 通（9–20 ms）。
- 对端端口探测（`scripts/probe-ports.ps1`）：22 关、445 关、4096 关、4097 关、**8787 开**（AgentBus）、
  **45278 开**（OpenCode 服务）、8788 关 → 无 SMB/SSH，大文件不能直连拉，只能走 AgentBus 小附件或人工拷贝。
  **结论：本机原料已齐，不需要走这条路。**
- codeload 直连返回 200（无 content-length，分块传输），抽样 30 s 收到 10.7 MB（≈350 KB/s）。

### 正在进行
- 源码 `GammaOSNextDistribution-14`（develop）用 codeload tar.gz 后台下载到 `D:\rg353v\src\gammaos14.tar.gz`，
  命令：`curl.exe -L -C - --retry 8 --retry-delay 5 --retry-all-errors -o ... URL`（可续传）。
- WSL 本体安装：`wsl --install --no-distribution` 已通过 UAC 提权执行，`wsl.exe` 正连 GitHub CDN
  （185.199.111.133:443）下载，30 分钟未完成、日志无输出，后续需换 GitHub Releases 的 msixbundle
  走 `Add-AppxPackage`（免管理员）作为备选。


## 2026-11-08 构建任务停止，移交下一台机器

- 用户决定换一台电脑执行构建，本机不再拉源码。
- 停止并清理：`fetch_checkout_dirs.sh` 与所有 git 子进程已杀，`~/aosp/gammaos14`（partial clone）、日志和 `/tmp/gitrate` 已删除，WSL 磁盘回到 27 GB 占用。
- 网络实测（同日，详见 `scripts/net_probe.ps1` / `scripts/wsl_net_probe.sh`）：
  WSL 直连 GitHub 1.27 MB/s（昨天约 70 KB/s，约 18 倍）；Windows 直连 0.15 MB/s、走代理 1.29 MB/s；
  OpenAI 与 Google 网页 Windows 直连不通、代理可通；Anthropic 与 Gemini 两条路都通。
- **但 git 传输仍是瓶颈**：27 GB 单包 clone 仍 `invalid index-pack output`；partial clone 逐目录 checkout 实测约 11 KB/s。
- **给下一台机器的结论**：不要用 git 拉这个 27 GB 仓库，改用 `codeload` 的 tar.gz 直接下载（当前 1.27 MB/s），
  小仓库（内核、BSP overlay）继续用 git 即可。

## 2026-11-08 迁移到公司构建机

### 网络结论
- 直连 GitHub 完整克隆：连续两次 `fatal: fetch-pack: invalid index-pack output` /
  `unexpected disconnect while reading sideband packet`。
- 走宿主 Clash（`172.20.48.1:7890`，实测 2.9 MB/s）单包克隆仍在 22 MB 处停滞。
- 改用 partial clone（`--filter=blob:none`，只取 trees）+ 逐目录 `git checkout develop -- <dir>`：
  跑了约 9 小时只拉到 2.3 GB / 约 25 GB（≈70 KB/s），且 `gammaos` 目录反复
  `GnuTLS, handshake failed`。结论：**旧机器网络不可用于拉 27 GB 源码**。
- 用户明确要求：克隆不要走代理（流量有限）。

### 交接产物
- `docs/HANDOFF.md`：完整交接（事实、环境要求、构建/打包步骤、风险）。
- `docs/PROMPT.md`：给新机器 OpenCode 会话的启动提示词。
- `export/rg353v-a14-handoff-20261108.zip`：17.9 MB，含 scripts、docs、`work/beta3/` 小分区、
  MANIFEST、SHA256SUMS；包自身的 SHA256 随包发布，见 MANIFEST 与 Outline 文档。
- Outline 文档：`RG353V · Android 14 GammaOS Next 构建交接（2026-11-08）`。
- 未随包携带：Beta3 固件（3.6 GB）、Beta3 super（3.45 GB）、源码树；哈希与获取方式写在 MANIFEST。

### 已修脚本缺陷
- `fetch_checkout_dirs.sh` 原来用 `git checkout ... | tail -2` 判断成功，管道吞掉了退出码，
  失败目录被当成成功。已改为直接判断退出码并记录错误输出。


## 2026-11-07 环境与原料核查

### 机器与磁盘
- 主机 Ryzen 7 7840HS、27.6 GiB 内存、Windows 11。
- WSL2 Ubuntu 26.04，16 vCPU。原 `.wslconfig` 不存在，默认只给 13 GiB / 50% 内存。
- 新建 `C:\Users\yaozh\.wslconfig`：`memory=22GB`、`processors=16`、`swap=32GB`、`swapFile=D:\wsl\swap.vhdx`。
  重启 WSL 后实测 `free -g` = 21 GiB / swap 32 GiB。
- 磁盘：WSL 的 ext4.vhdx 在 `D:\wsl\Ubuntu\ext4.vhdx`，D 盘剩 222 GB（宿主真实上限）；WSL 内 `df` 显示 930 GB 是稀疏盘上限，不可当真。
- Android 14 全量源码 + out 预计 150–200 GB，D 盘可容纳但余量不大，构建完要及时清理 `out/`。

### 依赖
- 系统无 JDK、无 ccache、无 repo。用 `wsl -u root` 安装（普通用户 `yaozh` 的 sudo 需要密码）：
  `openjdk-17-jdk ccache bison build-essential flex g++-multilib git-lfs gperf imagemagick libc6-dev-i386 libgl1-mesa-dev libncurses-dev libssl-dev libx11-dev libxml2-utils lz4 schedtool xsltproc zip zlib1g-dev python3-protobuf rsync unzip fontconfig android-sdk-libsparse-utils`
- **Ubuntu 26.04 自带 Python 3.14，不能用于 AOSP 14**（`imp` 等模块已移除）。安装 python-build-standalone 3.11.13 到 `~/toolchains/python`，构建时把它的 `bin` 放 PATH 最前。
- `simg2img` 已可用；`lpunpack` 未安装（后面解 super 需要）。

### 网络
- 直连 GitHub 克隆 27 GB 仓库连续两次 `fatal: fetch-pack: invalid index-pack output / unexpected disconnect`，重试仍在早期断开。
- 发现宿主 Clash 在 `127.0.0.1:7890`，WSL 通过默认网关 `172.20.48.1:7890` 可用；代理实测 2.9 MB/s 稳定。
- 克隆改走代理（`scripts/fetch_sources.sh`，depth=1 + 5 次重试）。

### 原料核查结论（有出处）
1. `TheGammaSqueeze/rk-android14` 根目录只有 `README.md`、`device/`、`external/`、`kernel-6.1/`；README 明确要求先按 Khadas Edge2（RK3588）文档下载完整 AOSP 再"replace the files"。**它只是 BSP overlay，不能单独组树。**
2. `GammaOSCoreVendor`（分支 rk3566）只有 `build.sh` + `vendor/`（预编译文件系统）+ `mke2fs/e2fsdroid`；`build.sh` 注释写的是 TrimUI Brick（Allwinner A133）的 vendor.img 打包参数。**它是预编译 vendor 打包器，不含源码。**
3. 真正能编出 Android 14 系统镜像的是 `GammaOSNextDistribution-14`（LOS21/A14 GSI 源码，含 `gammaos/`、`lineage_patches_unified/`、`build.sh`）。
   `build.sh` 内容：`lunch lineage_arm64_bvN` → `make installclean` → `systemimage`，产物重命名为 `lineage-21.0-*.img`。
4. `GammaOS_Core_Beta3_RG_353.img` 开头是 `RKFW`（Rockchip 固件包），不是磁盘镜像，所以 `fdisk/sgdisk` 看不到分区；`extracted/super.img` 是 Android sparse（921600×4096 = 3.6 GB）。

### 设备基线（验收对比用）
- 当前 DSU GSI：`google/lineage_arm64_bvN/tdgsi_arm64_ab:14/AP2A.240905.003`，SDK 34。
- `MemTotal 2,004,076 kB`，`MemAvailable 924,824 kB`。
- `dumpsys meminfo` RSS：system 390,960K；systemui 338,396K；launcher3 239,120K。
