# 排错

先分清故障层：本机网关 → Tailscale 发布 → Gemini 实际调用。所有命令在仓库目录执行。不要把完整私密连接 URL、配置或原始日志贴进公开 issue。

| 现象 | 检查与处理 |
| --- | --- |
| 配置脚本无法取得 DNS 名称 | 运行 `tailscale status`，先完成登录；不要填写示例域名蒙混配置。 |
| 本机检查失败 | 运行 `pwsh scripts/start.ps1`，确认 DeepWrite 安装路径正确且当前用户已登录；用 `node scripts/verify.cjs` 复核。不要为了排错把监听地址改成 `0.0.0.0`。 |
| 本机成功，公网失败 | 检查 `tailscale funnel status`、节点在线状态、真实 origin 与发布端口；用 `node scripts/verify.cjs --public` 验证。 |
| Funnel is not enabled on your tailnet | 按 CLI 提供的官方链接授权 Funnel，并确认 MagicDNS 与 HTTPS 已启用。重复运行不能代替网页授权。 |
| Fetching TLS certificate via ACME | 等待证书签发后重新验证；不要删除 Host/Origin 检查。 |
| 浏览器打开地址得到 405 | 当前传输为 JSON HTTP MCP，GET 不支持，可能返回 `SSE is not available`。使用验证脚本的 POST initialize、tools/list 和只读 tools/call。 |
| 本机伪造 X-Forwarded-Host 得到 421 | 这是预期安全拒绝。公网 Funnel 会把该头归一化为真实 hostname，同类公网 GET 因而得到 405，不能据此认定安全校验失效。 |
| Gemini 一直显示连接中 | 确认 Task 内通过 `@` 菜单实际选择 DeepWrite Funnel；确认完整 URL、权限选择，再调用一次 `get_app_status`，用追踪元数据核实真实调用。 |
| ngrok 能用而 Funnel 失败 | 检查 Funnel 独立网关使用真实 Funnel origin，未复用 ngrok 的 publicUrl、端口或 session 文件。 |
| 用户未登录时不可用 | unattended 只保障 Tailscale 服务；网关登录任务和 DeepWrite 仍依赖用户环境。登录后重新验证。 |
| 写入超时或 stale revision | 不自动重放写入；先重读保存结果与最新 revision，再决定下一次操作。 |

## 重连与自动恢复

`tailscale up` 要完整列出节点现有非默认参数；不要复制不完整的命令覆盖现有网络设置，也不要 `--reset`。新建专用节点的参考参数为：

```powershell
tailscale up --accept-dns=false --accept-routes=false --hostname=deepwrite-gemini --unattended
```

重连后检查 `tailscale funnel status` 并重新执行公网验证。不要默认更换 tailnet、节点名或出口来修连接；地址稳定依赖保留原节点身份及域名。

网关没有随登录恢复时，重新运行 `pwsh scripts/autostart.ps1`（自定义部署加 `-ConfigPath <配置路径>`），检查相应登录任务。任务名包含配置路径 hash，不要按其他部署的任务名操作。监护只恢复网关进程，不保证 Gemini Task 自动续跑，也不重放写入。

## 可公开的诊断

```powershell
node scripts/trace-summary.cjs --minutes 10
```

只分享去标识后的调用时间、工具名、状态码和耗时。分享前检查是否含真实 ts.net 域名、tailnet ID、账号邮箱、私有 Gemini 聊天链接、节点 ID、机器名或用户目录。配置、会话、完整连接 URL 和运行目录均不应上传。
