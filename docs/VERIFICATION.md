# 验证记录与复现

## 已有部署的历史结果

以下是 2026-11-30 已运行部署的去标识摘要，不代表下载仓库后已经完成验证，也不代替对仓库脚本本身的检查。

| 项目 | 实测结果 |
| --- | --- |
| 应用版本 | DeepWrite 1.9.2 |
| 网络版本 | Tailscale 1.104.7，Windows 官方 MSI 数字签名有效 |
| 本机 MCP | 13 项只读检查通过，发现 29 项工具 |
| 公网 MCP | 13 项只读检查通过，发现 29 项工具 |
| Gemini 首次实际调用 | `get_app_status` 成功，HTTP 200，工具处理耗时 429 ms |
| 恢复实验 | Tailscale down/up，并停止本通道网关进程；监护恢复网关，Funnel 地址保持不变 |
| 恢复后验证 | 公网 13 项再次通过；Gemini 再次 `get_app_status` 成功，HTTP 200，391 ms，`rendererReady=true` |
| 工具权限 | 原部署用户明确授权 29 项；不是新部署的默认授权策略 |

原始证据保存在原部署私有目录，不随公开仓库发布。未公开真实域名、身份信息、Gemini 私有会话或凭据。

## 本仓库整理版发布验证

2026-11-30 对本仓库整理版完成以下验证；它与上面的原运行实例历史证据分别记录。

| 项目 | 结果 |
| --- | --- |
| JavaScript 语法检查 | `npm run check` 通过，覆盖 19 个 JavaScript 文件 |
| 自动化测试 | `npm test`：36/36 通过，包含 Windows PowerShell 进程完整参数、当前用户计划任务归属回归检查 |
| PowerShell 语法 | 所有 PowerShell 脚本语法解析通过 |
| 独立临时部署 | 使用包含空格的独立临时 runtime 路径及端口 `18748`，运行 configure、start、autostart、supervise、stop 流程 |
| 临时部署真实 MCP | 13 项只读检查通过，发现 27 项原生工具 |
| 临时网关恢复 | 停止该临时 gateway 进程后监护自动恢复；再次 13 项检查通过 |
| 临时部署清理 | `stop.ps1 -DisableAutostart` 停止网关并禁用任务，随后仅注销已核对归属的临时测试任务 |
| 公共 verifier 对原 Funnel | 仓库 `verify.cjs` 对原运行 Funnel 的公网 13 项检查通过，发现 29 项工具 |

27 项来自 native-only 临时部署，原实例 29 项包含额外插件工具；工具数量可随原生版本和已装插件变化。`configure.ps1` 支持 `-NativeEntry` 和 `-PluginDirectory`；后者要求目标机已有 `mcp.cjs`、`mcp-client.cjs`，插件本身不随仓库分发。

整理版没有另行完成一次新的 Gemini 网页接入验收或正文写入复验。原实例的 Gemini 两次 status 成功仍仅属于上一节历史结果，不应误标为整理版新接入成功。

## 尚未覆盖的范围

- 正文读取、写入及保存后回读。
- 整机重启，以及登录前可用性。
- 多小时耐久、并发、吞吐或性能基准。
- 所有 29 项工具逐项业务行为。

两次 status 延迟只是单次工具处理时间，不能据此宣称性能提升或给出服务等级。Funnel Beta 和带宽限制见 [部署说明](DEPLOYMENT.md)。

## 新环境最小复现

```powershell
Set-Location 'D:\Tools\deepwrite--Funnel'
node scripts/verify.cjs
node scripts/verify.cjs --public
node scripts/trace-summary.cjs --minutes 10
```

自定义配置使用 `--config <配置路径>`。验证脚本仅执行 13 项只读检查，不修改作品。记录实际运行版本、日期、退出码与检查结果，再在 Gemini 网页 Task 中通过 `@` 选择 DeepWrite Funnel：

> 仅调用一次 get_app_status，报告 appVersion、rendererReady、activeRunCount 和 permissionMode，然后结束，不读写文档。

核对工具返回与追踪元数据，记录成功与耗时。必要时在用户允许的维护窗口复现网关恢复；Tailscale down 会影响该节点其他网络业务，不应作为日常验证默认步骤。不要为测试而删除节点、重建 tailnet 或重置 Funnel。

验收记录应明确“本机检查”“公网检查”“Gemini 实际调用”各自是否通过，并保留未测试项。分享前删除真实域名、tailnet ID、邮箱、私有聊天 URL、节点 ID、机器名和用户目录；不提交私有配置、会话或原始日志。
