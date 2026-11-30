# Windows 部署

链路为 Gemini 网页 Task → Tailscale Funnel HTTPS → `127.0.0.1:18747` 独立 MCP 网关 → 本机 DeepWrite 原生 MCP。无需自备域名；完整 MCP URL 含秘密访问密钥，不应公开。

## 1. 准备环境

准备 Windows 10/11、PowerShell 7（`pwsh`）、Node.js 22+ 和已安装的 DeepWrite。以下路径均为示例：

```powershell
Set-Location 'D:\Tools\deepwrite--Funnel'
$DeepWriteExe = 'D:\Apps\DeepWrite\DeepWrite.exe'
```

从 [Tailscale 官方下载页](https://tailscale.com/download/windows) 下载 Windows MSI，先检查签名。已部署环境实测版本为 1.104.7；新部署应使用官方支持的版本并重新验证。

```powershell
$Installer = 'D:\Tools\tailscale-setup.msi'
$Signature = Get-AuthenticodeSignature -LiteralPath $Installer
$Signature | Format-List Status,SignerCertificate
if ($Signature.Status -ne 'Valid' -or $Signature.SignerCertificate.Subject -notmatch 'Tailscale') {
    throw '安装包没有有效的 Tailscale 发布者签名'
}
```

核对发布者确为 Tailscale 后，在管理员 PowerShell 中安装：

```powershell
Start-Process msiexec.exe -Verb RunAs -Wait -ArgumentList @('/i', ('"' + $Installer + '"'), 'TS_NOLAUNCH=1', 'TS_ENABLEDNS=never', '/qn', '/norestart')
```

## 2. 登录 Tailscale

首次安装的新节点可以使用以下设置登录，浏览器完成本人账号授权：

```powershell
tailscale up --accept-dns=false --accept-routes=false --hostname=deepwrite-gemini --unattended
tailscale status
```

已有 Tailscale 部署先检查现有状态，不要为了本项目更换 tailnet、节点名、出口节点或其他网络设置。`tailscale up` 修改参数时须保留该节点所有现有非默认参数；上面的命令仅是全新节点示例，不是覆盖已有配置的通用命令。不要使用 `--reset`。

`--accept-dns=false` 不接管本机 DNS，`--accept-routes=false` 不接受广播路由。unattended 允许 Windows Tailscale 服务在无人登录时保持在线，但不代表 DeepWrite 网关也能在登录前工作。

## 3. 配置和本机验证

```powershell
pwsh scripts/configure.ps1 -DeepWriteExe $DeepWriteExe
pwsh scripts/start.ps1
node scripts/verify.cjs
```

配置脚本从本机 `tailscale status --json` 获取真实 DNS 名称；为空时先完成登录，再运行配置。不要把示例 `https://deepwrite-gemini.example-tailnet.ts.net` 填成真实部署地址。独立网关的允许 Origin 必须使用本节点真实 Funnel HTTPS origin。

可选参数为 `-Port 18747` 和 `-RuntimeDirectory <私有目录>`。另可用 `-NativeEntry <原生 MCP 入口路径>` 指定原生入口，或用 `-PluginDirectory <已安装插件目录>` 加载目标机已有插件；该目录须包含 `mcp.cjs` 和 `mcp-client.cjs`，仓库不捆绑插件。额外插件工具可能改变工具总数，不能用固定数量判断所有版本是否正常。

运行目录保存配置、访问密钥、完整连接 URL、会话及运行状态，属于私密部署数据；不要提交到 Git。自定义配置下，验证使用 `node scripts/verify.cjs --config <配置路径>`。

`start.ps1` 仅启动本机网关，不自动启用公网。网关应仅监听回环地址。不要复用 ngrok 网关的 `publicUrl` 或会话文件。

## 4. 发布 Funnel

在确认目标端口确为本部署后运行：

```powershell
tailscale funnel --bg http://127.0.0.1:18747
tailscale funnel status
node scripts/verify.cjs --public
```

首次需要在官方网页启用或授权 MagicDNS、HTTPS 与 Funnel；CLI 给出授权链接时完成该流程。HTTPS 证书首次签发可能需要等待。已有 HTTPS 443 发布时先检查归属，不要覆盖其他应用。

Funnel 地址示例为 `https://deepwrite-gemini.example-tailnet.ts.net`。完整连接地址还包含私密 MCP 路径，以本机配置输出为准，仅填入 Gemini 连接配置，不放入截图、聊天分享或 GitHub。

## 5. 接入 Gemini 网页

当前账号是否有自定义连接资格、支持哪些账号及功能，以 [Google 官方说明](https://support.google.com/gemini?p=lm_custom_connections) 为准；界面名称可能随版本变化。

1. 在 Gemini 官方网页进入 **Settings → Connectors → Create custom app**。
2. 从本部署 `runtime/connection-url.private.txt` 读取完整 URL，填入连接地址；自定义运行目录则使用该目录内的同名文件。不要只填 HTTPS origin，也不要公开文件内容。
3. 点击 **Next**，查看连接来源与信任提示，由用户确认信任后点击 **Connect**。
4. 保存名称为 **DeepWrite Funnel**，按目标用户意愿选择工具权限；未经明确授权，不要把全部工具设为 Always allow。
5. 刷新页面，重新打开连接设置，复核连接名称与权限已保存。
6. 进入 **Task**，在输入框输入 `@`，从菜单实际选择 **DeepWrite Funnel**。
7. 发送以下只读验收提示，核对工具实际返回及元数据：

> 请只通过本条消息选中的 DeepWrite Funnel 调用一次 get_app_status，报告 appVersion、rendererReady、activeRunCount 和 permissionMode，然后结束。不要读写文档，也不要运行代理。

不要把聊天中的应用名称文字当成已选中连接。更多使用边界见 [USAGE.md](USAGE.md)。

## 6. 登录后自动恢复

```powershell
pwsh scripts/autostart.ps1
```

可用 `-ConfigPath <配置路径>` 指定部署。它注册当前用户登录任务和后台监护，仅管理网关；任务名包含配置路径 hash，避免多个部署重名。Tailscale `--bg` 保存发布配置，重连时可继续使用原地址。电脑关机、休眠或断网期间不可用；当前网关和 DeepWrite 依赖用户登录。

停止本部署网关：

```powershell
pwsh scripts/stop.ps1 -DisableAutostart
```

需要时添加 `-ConfigPath <配置路径>`。该脚本不停止系统 Tailscale，也不清理其他端口。确认 HTTPS 443 发布属于本项目后，可单独撤销它：

```powershell
tailscale funnel --https=443 off
```

不要使用 `funnel reset` 清空其他发布。恢复公网发布时重新运行该部署的 `funnel --bg` 命令。

## 运行边界

Funnel 仍为 Beta，有不可配置的带宽限制，官方未公布数值。Personal 免费计划适用于非商业使用，收费写作或商业出版应自行核对计划资格。节点密钥通常默认约 180 天到期；检查实际到期时间，安排重新认证，不自动关闭到期机制。修改节点名、tailnet 域名或删除重建节点可能改变地址。

官方资料：[Funnel](https://tailscale.com/kb/1223/funnel)、[Funnel CLI](https://tailscale.com/kb/1311/tailscale-funnel)、[Windows unattended](https://tailscale.com/kb/1088/run-unattended)、[密钥到期](https://tailscale.com/kb/1028/key-expiry)、[价格与资格](https://tailscale.com/pricing)。
