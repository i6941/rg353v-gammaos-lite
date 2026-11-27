# 新机器启动提示词（复制给公司主机的 OpenCode 会话）

> 用法：把下面「提示词正文」整段粘贴到公司主机的 OpenCode 新会话里。包里已含脚本、
> 已解出的 Beta3 分区和交接文档，源码需要在目标机重新拉取。

---

## 提示词正文

我做的是一个长期项目：给 Anbernic RG353V（SoC RK3566，2 GB 内存）做 Android 14 的
GammaOS Next 系统镜像，替换现在只能跑半套功能的 GSI 注入方案。这台机器是新的构建机，
网络比我原来的电脑好；交接包在 `<包所在目录>`（里面有 docs/、scripts/、work/beta3/、
docs/HANDOFF.md 和本提示词）。

请先读 `docs/HANDOFF.md`（这是唯一的项目事实来源），再按下面顺序推进，全程把命令、
报错和修复写进 `docs/BUILD_LOG.md`。

### 已经核实、不要重复验证的结论（详见 HANDOFF §2）
- RG353V：vendor API 33 / VNDK 33，DTB compatible `rockchip,rk3566-rk817-tablet`，2 GB 内存。
- `GammaOSNextDistribution-14`（develop，HEAD fb4ecbf9ec）是唯一能编出 A14 系统镜像的源码树；
  入口 `build.sh` → `lineage_build_unified/buildbot_unified.sh treble 64VN` → `lunch lineage_arm64_bvN`。
- `rk-android14` 只是 Khadas/RK3588 BSP overlay，`GammaOSCoreVendor/rk3566` 只是预编译 vendor
  打包器，两者**不能**组成可编译的 RK3566 树。不要再尝试拼这两者。
- GammaOS Core Beta3 固件是 RKFW 包，内嵌 RKAF，分区偏移用 `scripts/rkfw_extract.py --list` 可查。

### 目标机环境（先做一次）
1. 确认：x86_64、≥16 线程、≥24 GB 内存、≥250 GB 可用磁盘、Ubuntu 22.04 或 24.04、
   JDK 17、Python 3.8–3.11。若磁盘或内存不够，先告诉我要怎么调整，不要硬上。
2. 按 HANDOFF §4.1 装依赖，`ccache -M 50G`。
3. 验证 GitHub 下载速度（`curl` 测 50 MB 左右的文件）；记录实测值。

### 阶段 A：源码与首次构建（第一优先级）
1. **优先用 tar.gz 拉源码**（旧机器实测 1.27 MB/s；27 GB 单包 git clone 反复 `invalid index-pack output`，
   逐目录 checkout 只有约 11 KB/s）：
   ```
   curl -L -o gammaos14.tar.gz https://codeload.github.com/TheGammaSqueeze/GammaOSNextDistribution-14/tar.gz/develop
   tar xzf gammaos14.tar.gz && mv GammaOSNextDistribution-14-develop gammaos14
   ```
   核对提交 `fb4ecbf9ec`（tar 包没有 `.git`，用 GitHub 页面或 API 确认分支 HEAD 一致）、`build/envsetup.sh` 存在。
   小仓库（RG353VKernel、rk-android14）继续用 git 即可。
2. 在 `frameworks/base` 里 grep `show_overlay`、`app_launched`，确认 GammaOS 的 framework
   补丁是否已 apply；把结果写进 BUILD_LOG。若没 apply，先查 `bootstrap.bash` / `apply_patches.sh`
   怎么用，再决定是否执行。
3. `source build/envsetup.sh && lunch lineage_arm64_bvN && m -j<核数> systemimage`。
   首次构建预计 1–3 小时；报错原样记录，修好再继续。产物 `out/target/product/arm64_bvN/system.img`。

### 阶段 B：设备配置
从 `work/beta3/` 和 Beta3 的 super 里取出 vendor、boot、dtbo、vbmeta、baseparameter，
和 `device/rockchip/rk356x`（从 `rk-android14` 取 overlay 只作参考）对照，确认 RG353V 的
面板、按键、电池、音频配置从哪来。产出 `docs/DEVICE_CONFIG.md`。

### 阶段 C：SD 卡镜像（不碰 eMMC）
1. 用 `lpdump` 读 Beta3 的 super 分组，按原结构用 `lpmake` 重建：system 用新编的，vendor 用 Beta3 的。
2. 按 HANDOFF §4.6 试两条路线：先试 Anbernic SDDiskTool（把新 super 装回 RKFW 再做 SD），
   不行就按 dArkOS/pa.img 的 GPT 布局自建。
3. 写 SD 卡前必须先让我确认目标盘（我会给你 lsblk 输出或盘符）。
4. 上机验证：开机、屏幕、触摸、手柄、音频、长按电源浮层、退出游戏回 XMB、内存对比基线。

### 硬约束
- **绝不写 eMMC**；只做 SD 卡。任何要写 eMMC 的动作先问我。
- 设备重启前先告诉我（当前设备在跑 DSU 测试镜像）。
- 不要用代理下载源码（流量有限）；直连或换镜像源，先测速再决定。
- 不要改 `tools/` 下的原始固件；解包产物放 `work/`。

### 汇报要求
每个阶段结束给一张表：做了什么、怎么验证、结论、风险。遇到需要我决策的（写 eMMC、
换构建路线、磁盘不足、需要额外下载 >10 GB 的原料），停下来问，不要自己拍板。

---

## 给会话的额外上下文（可选，粘贴时保留）

- 当前设备上跑的是 LineageOS 21 GSI（SDK 34），已经验证 gammaos-nano / drastic-nano 能跑 60 帧。
  缺的只有 framework 补丁（长按电源、退出游戏回 XMB）和系统裁剪（disable_32bit、audio log 降噪、
  swap、去 launcher），这些必须重编系统才能生效。
- 本机（旧机器）实测：直连 GitHub 约 70 KB/s，克隆 27 GB 不现实；公司网络是迁移的主要原因。
- 旧机器上已经做过的事：环境搭建、仓库性质核查、Beta3 固件解析（分区表见 HANDOFF §2.4）、
  小分区提取、设备内存基线采集。不要重做这些，直接复用 `work/beta3/` 和 HANDOFF 里的数据。
