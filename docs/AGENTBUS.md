# AgentBus：两台 OpenCode 互通「任务 + 文件」

模式 B。两台机器各自跑自己的 agent、各自的上下文和文件，互不执行对方命令；
中间只共享一个信箱服务，负责排队、认领、回执和附件。

## 为什么不用「连到对方服务」

`opencode --server` 连过去以后，工具是在对方机器上执行的——处理不了本机的问题。
AgentBus 只搬运文本和附件，执行永远发生在收件方自己的机器上。

## 架构

```
   pro14 的 OpenCode ──┐                    ┌── 公司主机的 OpenCode
   (token: laptop)     │                    │   (token: company)
                       └──► AgentBus ◄──────┘
                          (NAS, ZeroTier 内网)
                          SQLite/文件队列，任务持久化
```

- 每个机器一个 token，服务端由 token 判定「我是谁」，收件箱按身份隔离。
- 任务落盘（`data/tasks/*.json`），附件按 sha256 存 `data/blobs/`，断线不丢。
- `claim_task` 用 `O_EXCL` 锁，两个进程同时接单只有一个成功。
- MCP 走 Streamable HTTP，返回 `application/json`，零依赖（只用 Node 内置模块）。

## 工具

| 工具 | 作用 |
|---|---|
| `send_task(to, text, files[], idempotency_key?)` | 发需求（可带附件），返回 task_id；同一 key 重复发送返回原任务 |
| `poll_tasks(limit)` | 列出发给我、还没被接走的任务（顺带回收租约过期的任务） |
| `claim_task(id)` | 原子接单，返回正文、附件清单、`attempt` 与租约到期时间 |
| `renew_claim(id, attempt)` | 续租，长任务在到期前调用 |
| `get_file(id, name)` | 取附件内容（base64） |
| `reply_task(id, text, files[], attempt?)` | 交结果；`attempt` 不匹配说明你已不是持有者，会被拒绝 |
| `task_status(id)` | 查状态与结果 |
| `list_tasks(status?, limit?)` | 列出与我相关的任务 |

附件限制：单文件默认 16 MB、单次总量 64 MB（`maxFileMB` / `maxTotalMB` 可调）。
任务租约默认 30 分钟（`leaseMinutes`），过期由下一次 `poll_tasks` 放回队列并 `attempt+1`；
已完成任务默认保留 30 天（`retentionDays`），过期任务和无引用附件会自动清理。

## 部署

### 方式 1：直接跑在其中一台机器上（推荐）

信箱只需要「在有人收发时在线」。哪台机器平时不关，就放哪台；另一台连过去即可，不需要第三台设备。

```bash
# 在常开的那台机器上（例如公司主机）
cd tools/agentbus
cp config.example.json config.json && chmod 600 config.json   # Windows: icacls 收紧 ACL
node server.mjs --config config.json
```

常驻方式：Linux 用 systemd（`Restart=always`）；Windows 用计划任务 S4U，或用
`~/.config/aihub/QuietRun.exe` 作入口跳板，避免弹黑窗。

建议放在**公司主机**：它本来就是常开的构建机、网络更稳；笔记本睡眠或带走时，
投给它的任务仍然堆在队列里，等它开机再取。

#### Windows 常驻（公司主机）

```powershell
mkdir C:\agentbus
copy server.mjs,C:\agentbus\
icacls C:\agentbus\config.json /inheritance:r /grant:r "$($env:USERNAME):(R)"

schtasks /Create /TN AgentBus /SC ONSTART /RU "$env:USERNAME" /RL LIMITED /F `
  /TR "cmd /c cd /d C:\agentbus && \"C:\Program Files\nodejs\node.exe\" server.mjs --config config.json >> C:\agentbus\agentbus.log 2>&1"
```

坑（都来自实测和评审）：
- S4U 任务的 PATH 不含 node，**必须写绝对路径**；工作目录也要显式 `cd /d`。
- 计划任务里勾「如果任务失败，按以下频率重新启动：1 分钟」，不要靠 `-WindowStyle Hidden` 藏窗口。
- 开机时 ZeroTier 地址可能还没就绪；服务已内置 `EADDRNOTAVAIL` 每 5 秒重试。
- 日志要自己轮转（按天切分，或改用 nssm/pm2），否则单文件会一直涨。
- 防火墙只放行 ZeroTier 网卡：
  `netsh advfirewall firewall add rule name="AgentBus ZT" dir=in action=allow protocol=TCP localport=8787`
  （配合服务端绑定 ZT IP，其他网卡本来就到不了）。

### 方式 2：NAS 上的 Docker（可选）

只有当「两台机器都可能同时离线、又需要离线投递」时才值得上 NAS。代价是多一个
第三方依赖，并且属于共享服务变更（要读 AIHub 服务状态、打 `aihub.*` 标签、
同步 homelab-ops 台账）。

```bash
# 在 NAS 上
mkdir -p /vol4/docker/agentbus && cd /vol4/docker/agentbus
# 拷入 server.mjs、Dockerfile、compose.yaml
cp config.example.json config.json && chmod 600 config.json
docker compose up -d --build
curl -H 'Authorization: Bearer <token>' http://192.168.191.10:8787/health
```

`compose.yaml` 里端口绑定到 NAS 的 ZeroTier IP，不要用 `0.0.0.0`。

### 为什么不「两边各布一个、互相访问」

那是两个独立队列：A→B 的任务存在 A 的库里，B 必须等 A 在线才能取；A 一关机，
B 就取不到已经发出的任务，还得在两边各配两个 MCP server、维护两套 token。
一个共享信箱只有一份队列，谁先上线谁取，语义更简单，故障面更小。

### 方式 3：本机临时试用

```bash
node tools/agentbus/server.mjs --config tools/agentbus/config.json
```


## 两端 OpenCode 配置

```jsonc
{
  "mcp": {
    "servers": {
      "agentbus": {
        "type": "remote",
        "url": "http://192.168.191.10:8787/mcp",
        "oauth": false,
        "headers": { "Authorization": "Bearer {env:AGENTBUS_TOKEN}" }
      }
    }
  }
}
```

**坑（已实测）**：`{env:AGENTBUS_TOKEN}` 是在 **OpenCode 服务进程**的环境里解析的，
在你当前 shell 里 `export` 不起作用，会得到 `401 unauthorized`。两种解法：

1. 把变量塞进服务进程（会重启一次后台服务）：
   ```bash
   opencode service set env AGENTBUS_TOKEN <token>
   opencode service start
   ```
2. 或直接写 token 到项目配置（文件 ACL 限制为当前用户、加入 `.gitignore`）：
   ```jsonc
   "headers": { "Authorization": "Bearer <token>" }
   ```

`oauth: false` 必须写。不写的话 OpenCode 会先走 OAuth 发现流程，状态显示
`needs authentication`（实测）。

## 典型工作流

发件方（pro14）：
```
send_task(to="company", text="把 docs/HANDOFF.md 更新到最新构建结果，并回传 BUILD_LOG 摘要")
```

收件方（公司主机）在它自己的会话里：
```
poll_tasks() → claim_task(id) → 本地干活 → reply_task(id, "结果…", files=[...])
```

发件方取回：`task_status(id)` / `get_file`。

### 让 agent 主动轮询

在各自项目的 `AGENTS.md` 或一个 skill 里写一句，例如：

> 会话开始时如果 ident 是 company，先调用 `agentbus.list_tasks`；有 queued 任务就
> `claim_task` 并处理，完成后 `reply_task`。不要跨机器执行对方的命令，附件先落盘到 `work/inbox/`。

## 安全

- token 是两个身份的唯一凭据，泄露等于能让对方往你队列里塞任务，也能以你的身份读/接你的收件箱；每个机器一份，不复用。
- **token 只证明「是谁」，不证明「可以做什么」**。真正危险的是自动接单：对端发来的文本会变成本机上的操作。建议在各自 AGENTS.md 里加一条硬规则——涉及删除、覆盖、`git push`、写生产目录、安装软件的任务，先在本机向人确认，不自动执行。
- 服务只绑 ZeroTier 地址；不要开公网端口，也不用 `opencode pair --remote`。
- 附件按文件名白名单校验（禁止 `/`、`\`、`..`），但仍建议收件方写到 `work/inbox/` 后再处理。
- 服务端不执行任何命令，也不接触任何一方的文件系统，风险面只有「文本 + 附件」；但接收端的执行权限由接收端自己的 `permissions` 决定，必须单独收紧。

## 已知缺口（专家评审后保留的待办）

已补齐（2026-11-08）：
- **claim 租约 + fencing**：`claim_task` 返回 `attempt` 与 `lease_expires_at`；过期任务由 `poll_tasks` 放回队列，
  重新认领时 `attempt+1`；旧持有者用旧 `attempt` 回写会被拒绝。长任务用 `renew_claim` 续租。
- **发送幂等**：`send_task` 支持 `idempotency_key`，重复发送返回同一个 task_id。
- **清理**：`retentionDays`（默认 30 天）到期删除 done 任务，并删除没有任务引用的 blob；启动时和每 6 小时执行。

仍缺：
- 独立审计日志（任务文件已有 from/to/时间戳，但没有单独的操作流水）。

已修（2026-11-08 评审后）：
- `claim_task` 改为「先抢锁、再读任务」，消除两个进程基于旧快照同时接单的竞态；
- `reply_task` 同样加锁并拒绝重复交结果；
- 临时文件名的 PID 冲突已加随机后缀；
- `GET /tasks` 改为只返回与自己相关的任务（之前任一 token 能看到全部任务元数据）；
- 监听 ZeroTier 地址失败（开机时 ZT 未就绪，`EADDRNOTAVAIL`）会自动每 5 秒重试。

## 实测记录（2026-11-08，本机）

| 验证 | 结果 |
|---|---|
| `node test-client.mjs`（laptop ↔ company 完整往返） | 全部通过：7 个工具、附件一致性、重复 claim 被拒、结果回传、不存在任务报错 |
| `opencode2 mcp list`（指向本地 8787） | `agentbus connected`（`oauth:false` + 字面 token） |
| `opencode2 run` 要求 agent 调 `tools.agentbus.poll_tasks()` | agent 在 Code Mode 里成功调用，返回另一个身份发的任务原文 |
| 绑定 ZeroTier 地址（`192.168.191.136:8788`）跑全流程 | 服务正常监听 ZT 网卡；`/health` 正确 token 返回 `identity=laptop`，错误 token 401；`test-client.mjs` 走 ZT 地址 **ALL PASSED** |
| 崩溃恢复：发任务后强杀服务进程并重启 | 重启后 `poll_tasks` 仍能取到该任务（磁盘队列生效） |
| 幂等与租约（`leaseMinutes=0.05` 缩短租约） | 同 key 重复发送返回同一任务；8 个工具；租约过期后任务回队列、`attempt` 递增、旧 attempt 回写被拒；**ALL PASSED** |

## 排错

| 现象 | 原因 | 处理 |
|---|---|---|
| `needs authentication` | 配置里没写 `oauth: false` | 加上 |
| `failed: 401 unauthorized` | token 不一致，或 `{env:}` 没进服务进程环境 | 见上文两种解法 |
| `No MCP servers configured` | 当前目录的配置没被识别 | 用 `opencode mcp add` 让 CLI 写，或确认 `opencode.json` 位置 |
| 收不到任务 | `to` 写成了自己的身份 | `send_task` 拒绝发给自己的任务 |
| claim 报「已被接走」 | 另一个进程先接单 | 正常并发保护，重新 poll |
