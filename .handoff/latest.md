<!-- 由 /handoff-here 生成：2026-12-02T15:20:37.258Z，会话 ses_e440df856ffeA6tYWej6XNFLPg（原地压缩交接） -->

# RG353V / GammaOS V15 交接文件

工作目录：`C:\Users\Aaron\agent-mesh-workspace\353v-handoff-4356820f`

## 目标（原始需求与验收标准）

- 原始 `/goal`：做出并发布 V15 镜像。整树对齐上游 `f7162da`，包含 `gammaos-nano` 与 4 个模拟器子模块；编译 `system.img → super → RKFW → GitHub Release`。不可行则给出明确失败结论与原因。
- 附带目标：RG353V 装 GammaOS Next Lite（Android 14）到 eMMC；SD 卡 dArkOS EASYROMS 在 GammaOS 游戏壳可用；调性能；发布可复现脚本/补丁，镜像分片 <2 GB 放 Release。
- 当前子任务：为 N64 汉化 ROM 配高清纹理增强包，给用户候选游戏、资源链接和社区。

## 用户的原话要求与否决过的做法

### 硬性约束
- 未询问前不写 eMMC；先只用 SD。后已批准通过 RKFW 刷 eMMC，但每次高风险刷机仍先确认。
- 保持 `D:\rg353v\img` 原样；解包产物放 `work/`。
- 失败必须报原始错误，不静默重试。
- 大文件、慢速文件放 `E:`。
- 发布物必须可复用：repo 放脚本/配置，Release 放镜像分片（每片 <2 GB），别人不必重编译。
- 不可逆/高风险步骤（eMMC 刷写、分区）先确认。
- 偏好“好”方案，不要临时 hack。
- 最近原话：`你去找个原版呗`；`你让我找啥游戏来着，多个几个候选吧。另外国内没有汉化好的带增强的？`；`你在哪里看到的，给我链接，我去看看`；`或者有什么好的社区`；`go`。

### 明确禁止/否决
- 否决：1 TB NVMe 换机、CPU 换 7840HS、A14 内核升级。
- 否决：外部 Mupen64Plus AE / RetroArch UI 作为启动方式（nano 占 DRM，外部 App 无法显示）。
- 否决：全量 RKFW 包（`boot partition is not enough`）。
- 否决：RKDevTool 自带 `MiniLoaderAll.bin`（`Check Chip Fail`）；Beta3 的 `bootloader.img`（`wrong hash of loader`）。
- 否决：仅靠运行期 mount 块设备取巧访问 ROM；最终用 vold 自动挂载 exFAT + bind。
- 否决：OldBits Hub 下载（`/dl/` 返回 `{"error":"not found"}`，`cat.hub` 为 null）。
- 别再重蹈：把 5 GB `.hts` 直接丢进 `hires_texture/SUPER MARIO 64/`、只开 `txHiresEnable` 就认为完成——实测日志无 hires 行、无新缓存生成。

## 当前状态（已完成 / 进行中）

### 已完成
- 源码树完整：`WORKTREE_COMPLETE`，49/49 顶层条目，`git status` clean，HEAD `fb4ecbf9ec`。⚠️ 是否等于目标 `f7162da` 未确认。
- `lpdump`/`lpmake`/`lpunpack` 已构建；Beta3 super 元数据存 `docs/beta3-super-lpdump.txt`。
- `m systemimage` 产出 `ro.build.version.sdk=34`；super 重组 + `img2simg`。
- SD 16 GiB / 64 GB 镜像已写并启动；设备从 eMMC A14 启动（`androidboot.storagemedia=emmc`）；eMMC userdata 已擦除为 f2fs。
- TF 卡从 `E:\rg353v\img\card_backup.img` 恢复并校验字节一致。
- v10 镜像已刷入；`cardroms.log` 显示 `/mnt/media_rw/…` 与六个 bind；nano 缓存统计 NES 700、SNES 950、GBA 909、Genesis 532、N64 219、PSX 9。
- N64 Super Smash Bros 可运行；FPS 43.35 → 40.13 → 限频后 42.37。
- v10 Release 资产已分片并验证：`release-assets/update_v10_rkfw.img.part000/001/002`、`SHA256SUMS.parts`、`join-*.bat/.sh`。
- GitHub 仓库脚本已推送：`b4f3103..6e9a46a master -> master`（`https://github.com/i6941/rg353v-gammaos-lite.git`）。

### 进行中
- N64 高清纹理包在 RG353V 上是否真能加载；汉化 ROM 的 header/CRC 与纹理包匹配。
- 给用户整理候选游戏（汉化 + 高清增强）及链接、社区。
- V15 镜像未完成：`perf-mode.sh` 是否已烘焙未确认；LICENSE 未定；V15 Release 未发布。

### 阻塞/未决
- V15 源码是否对齐 `f7162da` 未确认。
- v10 是否包含 `perf-mode.sh` 未确认。
- 5.2 GB SM64 纹理包 vs 设备仅约 1.1 GB 可用内存，可行性存疑。
- GLideN64 读取 `.hts` 缓存的正确路径/选项未最终验证。

## 已做的决定（及原因）

- 源码用 `git clone --depth 1 --filter=blob:none` + 分批 `git sparse-checkout add`；codeload tar 不支持 Range，两次截断（5,135,601,664 B、6,932,014,012 B）。
- 构建目标：`lunch lineage_arm64_bvN-ap2a-userdebug`，产物在 `out/target/product/tdgsi_arm64_ab`。
- eMMC 用 RKFW **最小包**（loader + parameter + super）；`boot.img` 101,452 sectors，parameter 只有 `0x18c4b`（101,451），全量包必失败。
- RKFW loader 必须用官方 Beta3 的 `boot.bin`（453,056 B）和 `-RK3568`。
- 开 APEX 压缩（`unset OVERRIDE_PRODUCT_COMPRESSED_APEX`）缩小包体，接受首次启动慢。
- ROM 访问：vold 自动挂载 exFAT 到 `/mnt/media_rw/00000000-…0003`，再 bind 到 `/data/media/0/ROMs/<id>`；本机无 `/dev/block/mmcblk1`。
- N64 用 `libretro-core` + `mupen64plus_next_gles3_libretro_android.so`，不用 `custom-package`（外部 Mupen64Plus AE 与 nano 的 DRM 冲突）。
- 默认性能模式 `schedutil` + 1,800,000；`perf` 模式（performance + 1,992,000）按需 `perf-mode.sh`；内置 `cmd power set-fixed-performance-mode-enabled true` 无效。
- 纹理包策略：先用 OoT 小包（844 MB）验证通路，再试 SM64；汉化 ROM 打标准内部名 header；SM64 的 `.hts` 试放 `system/Mupen64plus/cache/`，OoT 的 PNG 源放 `system/hires_texture/THE LEGEND OF ZELDA/`；开详细日志再判定。

## 已排除的方向（试过但不行的，以及为什么）

- 全量 RKFW：`boot partition is not enough to save image!`。
- RKDevTool 自带 loader：`Check Chip Fail`；Beta3 `bootloader.img`：`wrong hash of loader`。
- 外部模拟器 App 启动：nano 在 DRM 模式，外部 UI 无法显示。
- N64 `custom-package`：同上 DRM 冲突。
- `cmd power set-fixed-performance-mode-enabled true`：本机无效果。
- 1 TB NVMe / 7840HS / A14 内核：用户明确放弃。
- OldBits Hub：站点 `/dl/` 404，Hub 未发布。
- 5 GB `.hts` 直接放 `hires_texture/SUPER MARIO 64/` + 仅 `txHiresEnable=True`：日志无 hires 行，无新 `.hts`，RSS 未明显上涨。
- 汉化 ROM 保留中文/乱码内部名：`Goodname` 为乱码或 `unknown rom`，纹理包不匹配。

## 当前假设（可能是错的）

- mupen64plus-nx 的 `.hts` 缓存实际读取路径可能是 `RetroArch/system/Mupen64plus/cache`（evilgames 文档），而 `hires_texture` 主要放 PNG 源。需实测。
- 当前日志仅 108 行、无 `GET_VARIABLE`，说明日志级别不够；开 `log_verbosity/verbose` 后才能看到 GLideN64 是否加载纹理。
- 汉化 ROM 打标准 header 后可被识别；但 CRC 与原版不同，纹理包按 CRC 匹配仍可能失败，需关 `LoadHiResCRCOnly` 或开 `EnableHiResAltCRC`。
- 5.2 GB SM64 包在 1.1 GB 可用内存下可能 OOM/极慢；OoT 844 MB 包更可行。
- 用户要的“原版”指非汉化原版 ROM，用于纹理包 CRC 匹配；汉化 + 增强可通过 iQue/header 补丁实现。
- v10 已含 cardroms 与 N64 核心；`perf-mode.sh` 未必已进 v10。

## 改动过的文件（路径 + 一句话）

- `AGENTS.md`：补充 `test_hires_pack.sh` 用法。
- `scripts/test_hires_pack.sh`：新增设备端无界面启动 N64 ROM，采样 RSS、新 `.hts`、内存、日志。
- `scripts/make_rkfw.ps1`：RKFW 打包并自检。
- `scripts/make_super.sh`：super 重组。
- `scripts/make_sd_image.sh`：SD 镜像生成。
- `scripts/make_gpt.py`：GPT 生成。
- `scripts/split-assets.sh`：Release 分片。
- `release/README.md`：复现、刷机、三个 RKFW 坑、cardroms 设计。
- `PROGRESS.md`：实时状态、证据、坑日志。
- `docs/beta3-super-lpdump.txt`：Beta3 super 元数据参考。
- `work/tree-patch/nano-cardroms.sh`、`nano-cardroms.rc`：ROM 卡 bind。
- `work/tree-patch/nano-lite-trim.sh`、`nano-lite-trim.rc`：精简与启动。
- `work/tree-patch/nano_systems.json`：系统清单。
- `work/tree-patch/perf-mode.sh`：性能模式切换（待确认是否烘焙）。
- `work/update_v10_rkfw.img`：当前可刷包 4,154,233,418 B。
- `work/unpack_official/boot.bin`：唯一可用 loader，453,056 B。
- `work/rkfw/Image/parameter.txt`：纯文本 parameter。
- `E:\rg353v\img\card_backup.img`：原 TF 卡备份（未改动）。
- `E:\rg353v\texturepacks\oot-community-retexture-v7.7z` / `oot_v7`：OoT 纹理包源。

## 证据（只保留决定结论的部分）

- `git push`：`b4f3103..6e9a46a master -> master`；PowerShell 报 exit 1 是 stderr 误报。
- RetroArch 1.22.1，加载 `mupen64plus_next_gles3_libretro_android.so`；GLES2，Mali-G52，GLES 3.2。
- SM64 `.hts`：`5,225,202,050 B`，位于 `system/hires_texture/SUPER MARIO 64/`。
- 改 header 后日志：`mupen64plus: Goodname: SUPER MARIO 64 (unknown rom)`；无 hires 行；`MemAvailable: 1,121,168 kB`；RetroArch RSS `365,520 kB`。
- OoT 汉化版 header：内部名 `LEGEND OF ZELDA CHN`，CRC `1C1E9B05 044FE4EB`，cart_id `ZLC`；`OOT-HD.z64` 内部名 `THE LEGEND OF ZELDA`；`oot_pack.tar` 844,325,376 B。
- `df /data`：21G 总，7.5G 用，13G 可用。
- 核心含 `txHiresEnable`、`LoadHiResTextures`、`EnableHiResAltCRC`、`LoadHiResCRCOnly`；当前 opt：`txHiresEnable=True`、`txHiresFullAlphaChannel=True`、`txCacheCompression=True`、`CorrectTexrectCoords=Off`。
- `system/Mupen64plus/` 目前只有 `mupen64plus.ini`，无 `cache` 目录；`hires_texture/` 下有 `SUPER MARIO 64` 和 `THE LEGEND OF ZELDA`。

## 下一步（按顺序，具体到命令或文件）

1. 读后台测试输出：  
   `Get-Content 'C:\Users\Aaron\.local\share\opencode\shell\2b9f5cddeadf36f0a1bc7d41136be9ba55aa04bd\sh_2370d64cf0017V3BIJ7kPuGwPI.out' -Tail 100`
2. 查设备是否在任何位置新生成了 `.hts/.htc`、RSS 与内存：  
   `adb -s d533f5221811d36 shell "find /storage/emulated/0/RetroArch/system -name '*.hts' -o -name '*.htc' 2>/dev/null; grep MemAvailable /proc/meminfo; ps -A -o NAME,RSS | grep -i retroarch"`
3. 按 evilgames 说明试 `.hts` 缓存路径：  
   `adb -s d533f5221811d36 shell "mkdir -p /storage/emulated/0/RetroArch/system/Mupen64plus/cache; mv '/storage/emulated/0/RetroArch/system/hires_texture/SUPER MARIO 64/SUPER MARIO 64_HIRESTEXTURES.hts' /storage/emulated/0/RetroArch/system/Mupen64plus/cache/"`  
   然后启动 `/sdcard/ROMs/n64/SM64-HD.z64`，观察日志与 RSS。
4. 开详细日志并改关键选项：  
   `adb shell sed -i 's/^log_verbosity = .*/log_verbosity = "true"/; s/^verbose = .*/verbose = "true"/' /storage/emulated/0/Android/data/com.retroarch.aarch64/files/retroarch.cfg`  
   `.opt` 中设 `CorrectTexrectCoords = "Auto"`、`LoadHiResCRCOnly = "False"`、`EnableHiResAltCRC = "True"`（存在才设），重启 RetroArch 测 OoT。
5. 若 OoT PNG 包仍不加载，改用 OoT 的 `.hts` 缓存版，或换更小纹理包；确认 GLideN64 包格式与核心版本匹配。
6. 整理候选清单并回复用户：SM64 Reloaded（evilgames.eu / GitHub GhostlyDark/SM64-Reloaded）、OoT Community Retexture v7、Majora’s Mask N64HD、神游官中 N64 合集、恶魔城默示录外传高清汉化版；附 OoT Randomizer Wiki、wlgooo、B站 `BV1Se41137UX` 等链接。
7. 核实 V15 源码：在源码树执行 `git log --oneline -1`、`git status`；若 HEAD 不是 `f7162da`，按“整树对齐上游”要求处理并记录差异。
8. 检查 v10 是否含 `perf-mode.sh`：`adb shell ls -l /system/bin/perf-mode.sh`，或解包 `work/update_v10_rkfw.img`。若不含，按压缩摘要烘焙：加入 `PRODUCT_COPY_FILES`，`nano-lite-trim.sh` 调用 `perf-mode.sh balance`；`m -j10 systemimage`；`make_super.sh`；`img2simg`；`scripts/make_rkfw.ps1 -Loader work\unpack_official\boot.bin -Chip RK3568`；`RKImageMaker -unpack` 自检；刷机前再问用户。
9. 让用户定 LICENSE；组装 GitHub repo（README、LICENSE、.gitignore、scripts、patches）；上传 V15 Release 分片。

## 先读这些文件

- `PROGRESS.md`
- `release/README.md`
- `AGENTS.md`
- `scripts/test_hires_pack.sh`
- `work/tree-patch/nano-cardroms.sh`
- `work/tree-patch/nano-lite-trim.sh`
- `work/tree-patch/perf-mode.sh`
- `docs/beta3-super-lpdump.txt`
- `work/rkfw/Image/parameter.txt`
