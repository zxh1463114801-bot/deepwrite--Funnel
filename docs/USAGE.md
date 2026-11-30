# Gemini 网页使用

先按 [部署说明](DEPLOYMENT.md) 完成本机与公网验证，在 Gemini 中配置名为 **DeepWrite Funnel** 的连接。连接 URL 使用本机生成的完整私密地址；仅有 origin 无法代替完整 MCP 地址。

1. 打开 Gemini 官方网页，选择 **Task**。
2. 输入 `@`，从菜单中实际选择 **DeepWrite Funnel**。
3. 再输入任务。普通文本写出应用名称不等于选中连接。
4. 按自己的需求授予工具权限；可以逐次确认，也可以对选定工具允许后续调用。

旧聊天中的 ngrok 连接不会自动改为 Funnel。新建或选用正确连接后先做一次只读探测：

> 请只通过本条消息选中的 DeepWrite Funnel 调用一次 get_app_status，报告 appVersion、rendererReady、activeRunCount 和 permissionMode，然后结束。不要读写文档，也不要运行代理。

实测版本暴露 29 项工具，但工具数量可能随 DeepWrite 版本变化。不要把“29 项 Always allow”当作部署要求：原部署用户明确授权过，新部署必须尊重目标用户的权限选择。Gemini 自身仍可能要求额外确认。

## 写入与恢复

写作前确认选中作品、章节与目标范围；写作后重新读取目标内容，核对保存结果。连接动画或模型声称已写完不能替代实际工具返回和保存验证。

连接中断后先检查应用状态。写操作不自动重放：超时可能发生在服务端已经完成写入之后，应先重读并核对，再决定是否重试。遇到 stale revision 先重新读取最新版本，再依据新 revision 修改。

## 本机维护

在仓库目录执行：

```powershell
node scripts/verify.cjs
node scripts/verify.cjs --public
node scripts/trace-summary.cjs --minutes 10
tailscale funnel status
```

验证仅做 13 项只读检查，包含工具发现与 `get_app_status`，不读写小说正文。自定义配置使用 `verify.cjs --config <配置路径>`。追踪摘要仅输出调用元数据，不输出正文、完整 URL 或访问密钥。

ngrok 可作为备用，但应使用不同本机端口、独立 Origin、访问密钥与会话文件。两条路线的公开域名和会话不能混用。
