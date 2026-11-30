# Gemini 网页通过 Tailscale Funnel 连接 DeepWrite

让 Gemini 官方网页的 **Task** 调用本机 DeepWrite 的 MCP 工具，读取、修改和保存文档。使用 Tailscale 提供的固定 HTTPS 地址，无需租服务器、自备域名或模型 API Key。

```mermaid
flowchart LR
  G[Gemini 官方网页 Task] -->|HTTPS MCP| F[Tailscale Funnel]
  F --> H[本机回环网关 127.0.0.1:18747]
  H --> B[按需启动原生 MCP 后端]
  B --> D[DeepWrite]
```

**每次选择 Task，并从 `@` 菜单实际选中已连接的 `DeepWrite Funnel` 应用。** 只输入应用名字不会建立工具引用。Gemini 网页账号的资格、额度和收费仍以 Google 的规则为准。

## 文档

| 需要 | 文档 |
| --- | --- |
| 在另一台 Windows 电脑部署 | [完整部署](docs/DEPLOYMENT.md) |
| 日常使用、授权和写入注意事项 | [使用说明](docs/USAGE.md) |
| 正在连接、证书、Host 校验、断线排查 | [故障排查](docs/TROUBLESHOOTING.md) |
| 已验证的范围及如何验收 | [验证记录](docs/VERIFICATION.md) |
| 直接交给其他智能体执行 | [部署工单](docs/AGENT-HANDOFF.md) |

## 快速开始

需要 Windows 10/11、PowerShell 7、Node.js 22+、已安装的 DeepWrite 和 Tailscale。先完成 Tailscale 登录、Funnel 官方网页授权，确认 Gemini 账号具有自定义 MCP 入口。详细安装和权限步骤见部署文档。

```powershell
git clone https://github.com/zxh1463114801-bot/deepwrite--Funnel.git
Set-Location -LiteralPath '.\deepwrite--Funnel'
npm run check
npm test

# 当前 Tailscale 节点须先登录，脚本自动读取这台电脑的真实 .ts.net 域名。
pwsh -NoProfile -File '.\scripts\configure.ps1' -DeepWriteExe 'D:\Apps\DeepWrite\DeepWrite.exe'

# 先启动本机网关和 DeepWrite，再做只读验证。
pwsh -NoProfile -File '.\scripts\start.ps1'
node '.\scripts\verify.cjs'

# 首次执行时按照 Tailscale 提示完成官网授权；不要与其他 Funnel 配置混用。
tailscale funnel --bg http://127.0.0.1:18747
node '.\scripts\verify.cjs' --public

# 需要登录 Windows 后自动启动与网关进程恢复时，再注册本部署的计划任务。
pwsh -NoProfile -File '.\scripts\autostart.ps1'
```

用本机编辑器打开 `runtime/connection-url.private.txt`，将完整私密地址填入 Gemini 的 MCP server URL。连接并命名为 `DeepWrite Funnel`，按自己的需要设置操作权限，再发送一次只读验证 Task。

```powershell
# 仅输出工具名称、成功/失败及耗时相关元数据，不打印正文、令牌或会话标识。
node '.\scripts\trace-summary.cjs' --minutes 10

# 停止这份部署的网关和监护任务；Funnel 公网发布需要另行关闭。
pwsh -NoProfile -File '.\scripts\stop.ps1'
```

## 已验证范围

2026-11-30，使用 DeepWrite 1.9.2、Tailscale 1.104.7：原运行实例的本机与公网各通过 13 项只读检查；Gemini Task 首次调用成功，Tailscale 断开重连和网关退出后自动恢复，再次调用成功；固定地址保持不变，工具清单为 29 项。

**本次 Funnel 验收仅调用 `get_app_status`，未验收小说写入、整机重启或长时间吞吐。** 仓库脚本从成功实例与同作者的可移植桥接整理而来；每台新电脑仍须完成本机、公网、Gemini 实际调用和独立测试文档的写入回读验收。

仓库整理版另通过 36 项离线测试、全部 JavaScript/PowerShell 语法检查，以及独立端口、含空格运行路径下的配置、只读调用、登录任务、进程恢复和停止检查。默认原生模式在本机发现 27 项工具；原运行实例含额外插件工具，发现 29 项。工具数随版本和显式插件配置变化，不要求凑齐固定数量。详情见[验证记录](docs/VERIFICATION.md)。

## 必须了解的限制

- Funnel 仍是 Beta，有官方未公布具体数值的带宽限制；它不是无限流量承诺。Personal 免费计划限非商业用途，详见 [Tailscale 定价](https://tailscale.com/pricing)。
- Tailscale unattended 可在 Windows 未登录时保持连接；本仓库网关计划任务和 DeepWrite 仍依赖用户登录。电脑关机、休眠或断网期间无法调用。
- 节点密钥默认会过期；请查看实际到期日。修改节点名、tailnet 名或删除重建节点可能改变地址。
- 网关保留 Host/Origin 校验和有界串行工具队列。更换公网 origin 时要停网关、备份并归档旧会话，不能直接复用其他隧道的会话文件。
- 静态令牌只放在私密 `/mcp/<令牌>` 地址中，本部署不使用旧 OAuth 授权页面。不要上传完整地址、运行时配置、日志、Tailscale 状态或小说正文。
- 不自动重放写入；出现 revision 冲突、权限请求或失败时，按工具返回信息处理，并回读确认重要修改。

代码仅依赖 Node.js 内置模块，软件本体与登录凭据均不随仓库发布。桥接核心源自 [deepwrite--gemini](https://github.com/zxh1463114801-bot/deepwrite--gemini)，保留同一 MIT 许可证，见 [LICENSE](LICENSE)。
