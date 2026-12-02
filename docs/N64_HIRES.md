# N64 高清纹理在 RG353V 上的实测事实（2026-12-03）

本文只记录**实测验证过**的结论，供以后复用，避免重复摸索。

## 1. 设备上有两个 N64 核心，但它们是同一份二进制

```
/data/user/0/com.retroarch.aarch64/cores/parallel_n64_libretro_android.so        md5 be0587dceba3e11da206e03e253c64e8
/data/user/0/com.retroarch.aarch64/cores/mupen64plus_next_gles3_libretro_android.so  md5 be0587dceba3e11da206e03e253c64e8
```

两者 md5 相同，都只声明 `parallel-n64-*` 这一套选项键（`mupen64plus-*` 键数为 0）。

## 2. 真正生效的核心选项文件（实测）

```
/storage/emulated/0/RetroArch/config/ParaLLEl N64/ParaLLEl N64.opt
```

验证方法：把 `parallel-n64-cpucore` 改成 `cached_interpreter`，日志从

```
mupen64plus: Starting R4300 emulator: Dynamic Recompiler (Ari64)
```

变成

```
mupen64plus: Starting R4300 emulator: Cached Interpreter
```

同样方法验证过**不生效**的文件：

- `RetroArch/config/Mupen64Plus-Next/Mupen64Plus-Next.opt`（键名 `mupen64plus-*`，核心不读）
- `files/retroarch-core-options.cfg`（全局，核心不读）
- 通过 `retroarch.cfg` 的 `core_options_path` 指定的自定义文件（核心不读）

## 3. 核心的数据目录与纹理路径

核心自己在 `system/ParallelN64/` 下创建了 `shaders/rice.keys`、`parallel_rdp.cache`，说明它的用户数据目录是：

```
/storage/emulated/0/RetroArch/system/ParallelN64/
```

因此 GLideN64 的纹理与缓存路径分别是：

```
system/ParallelN64/hires_texture/<ROM 内部名>/
system/ParallelN64/cache/<ROM 内部名>_HIRESTEXTURES.hts
```

放在 `system/hires_texture/` 或 `system/Mupen64plus/...` 下**不会**被读取（实测无任何加载迹象）。

## 4. 自动化启动拿不到画面

从 `am start` 启动 RetroArch 时，屏幕上始终是 nano 的 XMB（nano 占着 DRM），RetroArch 在后台渲染。**因此截图无法用于判断画质**，只能用内存曲线、缓存文件生成、日志三条间接指标。

## 5. 已验证的工具

- `scripts/test_hires_pack.sh`：启动 ROM 并采样 RSS / 新缓存 / 内存 / 日志（可选截图）。
- `scripts/n64_hires_state.sh`：只读体检核心、选项、包与缓存目录、日志。
- `scripts/n64_opt_probe.sh`：验证某个选项是否真被读取（改值→启动→抓日志→自动还原）。

## 6. 当前未解决的问题

在「插件已切 `gliden64`、`txHiresEnable=True`、包已放到 `system/ParallelN64/hires_texture/`」三者都成立的条件下，
测试仍无加载迹象（RSS 稳定在约 400 MB，未生成 `.hts`）。

剩下的唯一变量是 **ROM 与纹理包的 CRC 匹配**：卡上的时之笛、马里奥 64 都是汉化改版（时之笛内名 `LEGEND OF ZELDA CHN`、卡带 ID `ZLC`；马里奥内名原本为空、卡带 ID `BSMC`），
而纹理包按原版 ROM 的贴图 CRC 制作。需要一张原版（美版/日版）ROM 才能给出终审结论。
