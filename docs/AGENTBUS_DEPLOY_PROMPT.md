# AgentBus 部署提示词（给公司主机 / Windows）

> 用法：整段粘贴到公司主机上的 OpenCode 新会话。它会自己搭服务、配 MCP、做验收。
> 包位置先改成本机实际路径（包含 `tools/agentbus/` 和 `docs/AGENTBUS.md`）。

---

我在两台 Windows 机器之间搭一个「agent 信箱」：两台各跑自己的 OpenCode，通过 ZeroTier 内网互相投递
需求文本和附件，各自在本机执行，不暴露任何一方的 OpenCode 服务，也不允许对方执行命令。这台公司主机
是常开的那台，信箱服务放在这里。材料在当前目录（含 `tools/agentbus/`、`docs/AGENTBUS.md`）。

请按下面做，做完给我一张验收表（做了什么 / 怎么验证 / 结果 / 风险）：

1. 环境检查：`node --version`（需要 22+）、`Get-NetIPAddress` 找到 ZeroTier 网卡地址（接口名含
   `ZeroTier One`）。把地址和 node 绝对路径记下来。
2. 部署目录 `C:\agentbus`：拷入 `server.mjs`。生成两份随机 token（用
   `node -e "console.log(require('crypto').randomBytes(24).toString('hex'))"`），写 `config.json`：
   `{"port":8787,"host":"<ZeroTier IP>","tokens":{"<token-company>":"company","<token-laptop>":"laptop"}}`。
   用 `icacls` 去掉继承、只给当前用户读权限。**不要把 token 贴到聊天里**，只告诉我它是哪个变量/文件。
3. 启动并自检：`node server.mjs --config config.json`；用 `curl`/`Invoke-RestMethod` 带 Bearer 请求
   `http://<ZeroTier IP>:8787/health` 应为 200，错误 token 应为 401。然后停掉，改成常驻。
4. 常驻：用计划任务 S4U（不要 `-WindowStyle Hidden`），`/TR` 里写 node 绝对路径和 `cd /d C:\agentbus`，
   输出重定向到 `agentbus.log`；勾选失败后 1 分钟重试。开机时 ZeroTier 可能未就绪，服务会自动每 5 秒
   重试绑定，确认日志里有 `listening`。
5. 防火墙：只放行 TCP 8787；因为服务已绑定 ZeroTier IP，不要额外开放其他网卡。
6. 配本机 OpenCode：项目 `opencode.json` 里加
   `mcp.servers.agentbus = { type:"remote", url:"http://<ZeroTier IP>:8787/mcp", oauth:false,
   headers:{ Authorization:"Bearer {env:AGENTBUS_TOKEN}" } }`；
   用 `opencode service set env AGENTBUS_TOKEN <token-company>` 注入变量并 `opencode service start`。
   `opencode mcp list` 必须显示 `agentbus connected`。
7. 端到端验收（用本机两个 token 模拟两台机器）：在 `tools/agentbus/` 下
   `node test-client.mjs http://<ZeroTier IP>:8787/mcp <token-laptop> <token-company>`，
   必须 `ALL PASSED`（含并发抢单只有一个成功、`/tasks` 只返回自己相关任务）。
8. 真实跨机验收：等笔记本电脑那边连上来，让它发一条带附件任务，你 `poll_tasks` → `claim_task` →
   本地处理 → `reply_task` 带结果附件；确认两侧 `task_status` 为 done、附件字节一致。
9. 写回 `docs/BUILD_LOG.md`（或本机的 AGENTBUS 部署记录）：命令、报错、修复、最终地址和身份名。
   仓库同步后把结论追加到 Outline《AgentBus 双机互通：方案评审与部署》。

硬约束：不写 eMMC、不动现有 OpenCode 数据库、不为省事把 token 写进 git 或聊天；任何要改共享服务的
动作先问。附件超过 16 MB 不要走信箱，改用 NAS 或 Forgejo。
