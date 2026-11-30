# 给后续代理的交接

## 目标与边界

维护 Gemini 网页 Task → Tailscale Funnel → Windows 本机 DeepWrite MCP 路线。不要把任务改成自建 LLM API，也不要要求自备域名或迁移已有 tailnet。默认端口 `18747`，示例仓库目录 `D:\Tools\deepwrite--Funnel`，示例程序 `D:\Apps\DeepWrite\DeepWrite.exe`。

公开文档仅使用示例 origin `https://deepwrite-gemini.example-tailnet.ts.net`；配置时必须从本机 Tailscale 获取真实 DNS 名称。不要读取、输出或提交不必要的运行凭据、完整连接 URL、会话内容或正文日志。

## 操作接口

| 操作 | 命令 |
| --- | --- |
| 配置 | `pwsh scripts/configure.ps1 -DeepWriteExe <真实安装路径>`，可选 `-Port 18747 -RuntimeDirectory <私有目录>` |
| 本机启动 | `pwsh scripts/start.ps1`；不自动开启公网 |
| 只读验证 | `node scripts/verify.cjs [--config <配置路径>] [--public]` |
| 登录监护 | `pwsh scripts/autostart.ps1 [-ConfigPath <配置路径>]` |
| 停止本部署 | `pwsh scripts/stop.ps1 [-ConfigPath <配置路径>] [-DisableAutostart]` |
| 元数据摘要 | `node scripts/trace-summary.cjs --minutes 10` |
| 发布公网 | `tailscale funnel --bg http://127.0.0.1:18747` |

配置后核对命令输出所示的真实私有路径。保留现有 Tailscale 配置；`up` 改参时须带全现有非默认参数，禁用 `--reset`。不要终止系统 Tailscale、扫描杀掉其他端口进程或清空其他 Funnel 发布。任务名按配置路径 hash 隔离。

## 不可削弱的连接约束

- 网关只监听回环地址；独立 Funnel origin 必须是真实域名。
- 保留秘密访问路径、Host/Origin、会话与协议校验；不要为让检查变绿删除校验。
- Funnel 重写 `X-Forwarded-Host`。本机伪造头预期 421；公网规范化后的 GET 预期 405 / `SSE is not available`。
- ngrok 备用必须使用不同端口与独立会话，不复用 publicUrl。
- 用户自己选择 Gemini 工具权限；没有明确授权不得一键全量 Always allow。
- 写操作不自动重放；stale revision 先重读。恢复网关不等于恢复上游 Task。

## 验证和交付

先本机 13 项只读检查，再公网 13 项，最后让 Gemini 在 Task 内从 `@` 菜单选连接，实际调用一次 `get_app_status`。检查真实工具元数据，不能用动画或模型口述替代成功证据。公开报告只保留去标识的结果。

历史证据与缺口见 [VERIFICATION.md](VERIFICATION.md)。整机重启、正文写入、多小时耐久和性能均需另行明确测试；不得沿用历史结果宣称新环境通过。Tailscale unattended 不代表用户登录前 DeepWrite 可用。核对节点密钥实际到期时间，不自动关闭到期机制。
