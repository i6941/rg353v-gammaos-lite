# 两台机器上的 OpenCode 直连（ZeroTier 内网）

目的：不再靠打包 zip + 人工拷贝交接，而是让两台机器上的 OpenCode 直接互相投递需求、共享文件与上下文。

## 0. 现状（2026-11-08 实测）

| 项 | 值 | 取证 |
|---|---|---|
| ZeroTier 网络 | `d5e5fb65371d1e07` | `Get-NetAdapter` 显示 `ZeroTier One [d5e5fb65371d1e07]` |
| 本机 ZeroTier IP | `192.168.191.136/24` | `Get-NetIPAddress` |
| 本机 OpenCode 服务 | `http://192.168.191.136:45278`（同时监听 127.0.0.1 / LAN / ZT） | `opencode2 api get /api/info` |
| 未认证访问 | `401` | `Invoke-WebRequest http://192.168.191.136:45278/api/info` |
| 版本 | `opencode v2.2.6` | `opencode2 --version` |

说明：服务默认就监听在包括 ZeroTier 在内的所有网卡上，但**必须认证**。认证有两种：
固定密码（`OPENCODE_PASSWORD`）或一次性配对链接（`opencode pair`）。

### 0.1 本机已实测（2026-11-08）

为避免改动正在承载本会话的主服务，另起了一个隔离的临时服务做验证（`OPENCODE_DB` 指向临时库、端口 4097）：

| 步骤 | 结果 |
|---|---|
| `OPENCODE_PASSWORD=... opencode serve --hostname 127.0.0.1 --port 4097` | 服务正常启动 |
| `check-remote-opencode.ps1` 带正确密码 | `OK version=2.2.6 pid=27152 host=pro14` |
| 同一个脚本带错误密码 | `AUTH_FAILED 401` |
| `opencode2 --server http://127.0.0.1:4097 run "只回复 OK"` | 远端会话 `ses_e476...` 返回 `OK`，`cost=0`，输入 16,439 tokens |

结论：跨实例「带密码连接 → 远端会话执行 → 拿回结果」整条链路可用；把 `127.0.0.1` 换成 ZeroTier 地址即是跨机场景。
临时服务与临时数据库已清理，主服务（pid 13540）未受影响。

## 1. 两种协作方式

### A. 共用一台常驻服务（推荐先用）
把公司主机设成常驻服务，本机用 `--server` 连过去。会话、工作目录、文件、工具执行都在公司主机上，
「把需求和文件转过去」变成「在那个会话里说一句话」。

优点：零额外组件、上下文不丢、文件天然共享。
代价：需要公司主机常开；网络断了要重新连（事件流无重放）。

### B. 两台各自跑服务 + 共享信箱
两边都是独立服务、独立上下文。跨机器投递靠一个共享 MCP「信箱」（跑在 NAS 上）。
适合：各自的代码/文件不能离开本机；需要异步排队、断线可续。

## 2. 服务器端部署（公司主机）

### Linux / WSL
```bash
# 1) 固定密码，不要写进 shell 历史
sudo install -m 600 /dev/null /etc/opencode.env
echo 'OPENCODE_PASSWORD=<长密码>' | sudo tee /etc/opencode.env >/dev/null

# 2) 前台验证
sudo env $(cat /etc/opencode.env) opencode serve --hostname 0.0.0.0 --port 4096

# 3) systemd 常驻
sudo tee /etc/systemd/system/opencode.service >/dev/null <<'EOF'
[Unit]
Description=OpenCode server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
EnvironmentFile=/etc/opencode.env
ExecStart=/usr/local/bin/opencode serve --hostname 0.0.0.0 --port 4096
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload && sudo systemctl enable --now opencode
```

### Windows
OpenCode 的 `serve` 是纯后台进程，按项目规范用计划任务 **S4U** 启动，避免弹黑窗：

```powershell
# 以管理员执行一次
$envFile = 'C:\Users\<user>\.config\opencode\server.env'   # 内容 OPENCODE_PASSWORD=...
schtasks /Create /TN "OpenCodeServer" /SC ONLOGON /RU "<user>" /RL LIMITED `
  /TR "cmd /c set /p OPENCODE_PASSWORD=<`"$envFile`" & opencode2 serve --hostname 0.0.0.0 --port 4096"
```
更稳的做法：用 `~/.config/aihub/QuietRun.exe` 作为入口跳板拉 `opencode2 serve`（见项目 AGENTS 的静默运行规范）；
密码放 ACL 受限的本地文件，不要放注册表明文。

### 只监听 ZeroTier（更安全）
如果只想让 ZT 网内可达，用 ZT 网卡地址代替 `0.0.0.0`：
```bash
opencode serve --hostname 192.168.191.x --port 4096
```

## 3. 客户端接入（本机）

```powershell
$env:OPENCODE_PASSWORD = '<和服务器一致的密码>'
opencode2 --server http://192.168.191.<peer>:4096
# 或者只跑一次性任务：
opencode2 --server http://192.168.191.<peer>:4096 run "把 docs/HANDOFF.md 读一遍，回答三个风险点"
```

或者用一次性配对（在服务器上执行，5 分钟过期、只能用一次）：
```bash
opencode pair          # 打印链接（含二维码），粘贴到另一台机器的桌面端/网页
```

验证连通（不打印密码）：
```powershell
$u='http://192.168.191.<peer>:4096'; $p=$env:OPENCODE_PASSWORD
try { (Invoke-RestMethod -Uri "$u/api/info" -Headers @{Authorization='Basic '+[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("opencode:$p"))}).version } catch { "FAIL " + [int]$_.Exception.Response.StatusCode }
```

## 4. 需求与文件怎么过去

| 场景 | 做法 |
|---|---|
| 同一台常驻服务 | 直接在目标会话里发 prompt（`POST /api/session/{id}/prompt`）；文件就在服务器工作目录 |
| 本机文件给远端 | `git push` 到 Forgejo 后远端 `git pull`；或 ZeroTier 网内 `scp`/共享盘 |
| 远端产物给本机 | 同上反向；大文件走 NAS（ZT 内网） |
| 往正在跑的会话插话 | `POST /api/session/{id}/inbox`，`delivery` 选 `steer`（打断并插入）或 `queue` |
| 两个独立 agent 互相派活 | 见 §6 信箱 |

## 5. 验收清单
1. `curl -u opencode:<pass> http://<peer>:4096/api/info` 返回 200 且版本一致；
2. `opencode --server` 进去后能看到远端会话列表；
3. 在 A 机器创建会话，B 机器能列出并继续；
4. 从 A 投递一条需求，B 的会话收到并执行；
5. 断网重连后能重新订阅事件（无重放，属预期）。

## 6. 双服务信箱（可选，需要时再搭）

单文件 Node 服务 + SQLite，Docker 跑在 NAS（ZT 内网），两台机器各自：
```
opencode mcp add agentbus --url http://<nas-zt-ip>:8787/mcp
```
工具面：`send_task(to, text, files[])`、`poll_tasks()`、`claim_task(id)`、`reply_task(id, text, files[])`、`task_status(id)`。
文件用 base64 或共享路径引用；任务持久化，断线不丢。

## 7. 排错

| 现象 | 原因 | 处理 |
|---|---|---|
| 401 | 密码不一致 / 没带 `OPENCODE_PASSWORD` | 两端用同一个密码；或改用 pair 链接 |
| 连接被拒 | 服务只听 127.0.0.1 | `--hostname 0.0.0.0` 或 ZT 网卡地址 |
| ZT 上 ping 不通 | 网络是 managed 模式且未授权设备 | ZeroTier Central 里 approve 该设备 |
| 时通时断 | Windows 防火墙 / MTU | 放行 4096；ZT MTU 默认 2800，大响应可能分片 |
| 事件流断 | 官方设计：live-only、无重放 | 重新订阅；需要可靠投递就用信箱 |
| 端口冲突 | Windows 保留 49152+ | 用 4096 这类低位端口 |

## 8. 安全
- **不要用 `opencode pair --remote`**：它会把服务暴露到公网。ZT 内网已经够用。
- 配对链接等于整机工具执行权，一次性、5 分钟过期，别贴到公共频道。
- 远端服务用 `permissions` 限制危险操作（禁止 push、禁止写生产目录）。
- 密码只放环境变量或 ACL 受限文件；不进记忆、不进 git、不打印。

## 参考
- 官方 Web/配对/独立服务：https://opencode.ai/v2/docs/cli/web/
- 官方 CLI（`--server`、`--standalone`）：https://opencode.ai/docs/cli
- API（`/api/session/{id}/prompt`、`/inbox`、`/api/event`、`/api/rpc`）：https://opencode.ai/docs/api
