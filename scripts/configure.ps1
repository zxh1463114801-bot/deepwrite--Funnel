#Requires -Version 7.0
param(
    [Parameter(Mandatory)][string]$DeepWriteExe,
    [string]$TailscaleExe,
    [string]$RuntimeDirectory = (Join-Path $PSScriptRoot '../runtime'),
    [ValidateRange(1024,65535)][int]$Port = 18747,
    [string]$PluginDirectory,
    [string]$NativeEntry
)
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Windows and PowerShell 7 are required.' }
$funnelNode = Get-Command node -ErrorAction Stop
$funnelNodeVersion = & $funnelNode.Source -p 'process.versions.node'
if ($LASTEXITCODE -ne 0 -or [int]($funnelNodeVersion.Split('.')[0]) -lt 22) { throw 'Node.js 22 or newer is required.' }
$funnelDeepWrite = (Get-Item -LiteralPath $DeepWriteExe -ErrorAction Stop).FullName
if (-not (Test-Path -LiteralPath $funnelDeepWrite -PathType Leaf)) { throw 'DeepWriteExe must be an installed executable file.' }
if (-not $TailscaleExe) {
    $funnelTsCommand = Get-Command tailscale -ErrorAction SilentlyContinue
    $TailscaleExe = if ($funnelTsCommand) { $funnelTsCommand.Source } else { Join-Path $env:ProgramFiles 'Tailscale/tailscale.exe' }
}
$funnelTailscale = (Get-Item -LiteralPath $TailscaleExe -ErrorAction Stop).FullName
$funnelStatusText = & $funnelTailscale status --json
if ($LASTEXITCODE -ne 0) { throw 'Cannot read Tailscale status; install and sign in first.' }
$funnelStatus = $funnelStatusText | ConvertFrom-Json
if ($funnelStatus.BackendState -ne 'Running' -or -not $funnelStatus.Self.Online) { throw 'Tailscale must be signed in and online before configuring this gateway.' }
$funnelDnsName = ([string]$funnelStatus.Self.DNSName).TrimEnd('.')
if ($funnelDnsName -notmatch '^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.ts\.net$') { throw 'Tailscale did not return a valid node.ts.net hostname.' }
if ($PluginDirectory) {
    $PluginDirectory = (Resolve-Path -LiteralPath $PluginDirectory -ErrorAction Stop).Path
    foreach ($funnelPluginFile in @('mcp.cjs','mcp-client.cjs')) {
        if (-not (Test-Path -LiteralPath (Join-Path $PluginDirectory $funnelPluginFile) -PathType Leaf)) { throw "Missing optional plugin file: $funnelPluginFile" }
    }
}
if ($NativeEntry) { $NativeEntry = [IO.Path]::GetFullPath($NativeEntry) }
$funnelRuntime = [IO.Path]::GetFullPath($RuntimeDirectory)
if ($funnelRuntime.TrimEnd('\','/') -eq [IO.Path]::GetPathRoot($funnelRuntime).TrimEnd('\','/')) { throw 'A drive root cannot be the private runtime directory.' }
if (Test-Path -LiteralPath $funnelRuntime) {
    if (@(Get-ChildItem -LiteralPath $funnelRuntime -Force).Count) { throw 'Runtime directory is not empty; nothing was overwritten. Reuse its configuration or choose an empty directory.' }
} else { New-Item -ItemType Directory -Path $funnelRuntime -ErrorAction Stop | Out-Null }
if ((Get-Item -LiteralPath $funnelRuntime).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Use a real runtime directory, not a symbolic link or junction.' }
$funnelUserSid = [Security.Principal.WindowsIdentity]::GetCurrent().User
$funnelSystemSid = [Security.Principal.SecurityIdentifier]::new('S-1-5-18')
$funnelAcl = [Security.AccessControl.DirectorySecurity]::new()
$funnelAcl.SetAccessRuleProtection($true,$false)
foreach ($funnelSid in @($funnelUserSid,$funnelSystemSid)) {
    $funnelAcl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($funnelSid,[Security.AccessControl.FileSystemRights]::FullControl,[Security.AccessControl.InheritanceFlags]'ContainerInherit,ObjectInherit',[Security.AccessControl.PropagationFlags]::None,[Security.AccessControl.AccessControlType]::Allow))
}
Set-Acl -LiteralPath $funnelRuntime -AclObject $funnelAcl -ErrorAction Stop
$funnelCheckedAcl = Get-Acl -LiteralPath $funnelRuntime
$funnelRules = @($funnelCheckedAcl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier]))
if (-not $funnelCheckedAcl.AreAccessRulesProtected -or $funnelRules.Count -ne 2 -or @($funnelRules | Where-Object { $_.IsInherited -or $_.AccessControlType -ne 'Allow' -or $_.IdentityReference.Value -notin @($funnelUserSid.Value,$funnelSystemSid.Value) -or $_.FileSystemRights -ne [Security.AccessControl.FileSystemRights]::FullControl }).Count) { throw 'Private directory ACL verification failed; no credentials were written.' }
New-Item -ItemType Directory -Path (Join-Path $funnelRuntime 'session-state'),(Join-Path $funnelRuntime 'backups') | Out-Null
function New-PrivateToken { [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).TrimEnd('=').Replace('+','-').Replace('/','_') }
$funnelConfig = [ordered]@{
    publicUrl = "https://$funnelDnsName"; port = $Port; deepwriteExe = $funnelDeepWrite
    clientId = ('gemini-funnel-' + [guid]::NewGuid().ToString('N'))
    clientSecret = New-PrivateToken; approvalKey = New-PrivateToken; staticAccessToken = New-PrivateToken
    sessionStateFile = (Join-Path $funnelRuntime 'session-state/sessions.private.json')
    transportTraceFile = (Join-Path $funnelRuntime 'transport-trace.jsonl')
}
if ($PluginDirectory) { $funnelConfig.pluginDirectory = $PluginDirectory }
if ($NativeEntry) { $funnelConfig.nativeEntry = $NativeEntry }
$funnelConfigPath = Join-Path $funnelRuntime 'config.json'
$funnelConfigBytes = [Text.UTF8Encoding]::new($false).GetBytes(($funnelConfig | ConvertTo-Json -Depth 8))
$funnelConfigStream = [IO.File]::Open($funnelConfigPath,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write)
try { $funnelConfigStream.Write($funnelConfigBytes,0,$funnelConfigBytes.Length) } finally { $funnelConfigStream.Dispose() }
[IO.File]::WriteAllText((Join-Path $funnelRuntime 'connection-url.private.txt'),($funnelConfig.publicUrl+'/mcp/'+$funnelConfig.staticAccessToken),[Text.UTF8Encoding]::new($false))
Write-Output "Configuration created: $funnelConfigPath"
Write-Output 'Fresh local credentials generated; their values are not printed. The existing Tailscale settings and Funnel routes were not changed.'
