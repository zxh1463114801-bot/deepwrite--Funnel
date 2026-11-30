#Requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot '../runtime/config.json'))
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Windows and PowerShell 7 are required.' }
. (Join-Path $PSScriptRoot 'runtime.ps1')
$funnelContext = Read-BridgeContext $ConfigPath
$funnelBridge = Find-BridgeProcess $funnelContext
if (-not $funnelBridge) {
    $funnelArguments = '"{0}" "{1}"' -f $funnelContext.Server,$funnelContext.ConfigPath
    $funnelStarted = Start-Process -FilePath $funnelContext.Node -ArgumentList $funnelArguments -WorkingDirectory $funnelContext.Runtime -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $funnelContext.Runtime 'server.stdout.log') -RedirectStandardError (Join-Path $funnelContext.Runtime 'server.stderr.log')
    [IO.File]::WriteAllText((Join-Path $funnelContext.Runtime 'server.pid'),[string]$funnelStarted.Id)
    for ($funnelAttempt=0; $funnelAttempt -lt 30; $funnelAttempt++) {
        Start-Sleep -Milliseconds 200
        if ($funnelStarted.HasExited) { throw 'Gateway exited; inspect the private server.stderr.log.' }
        $funnelBridge = Find-BridgeProcess $funnelContext
        if ($funnelBridge) { break }
    }
    if (-not $funnelBridge) { throw 'Gateway did not open its loopback port.' }
}
Write-Output "Gateway is listening on 127.0.0.1:$($funnelContext.Config.port). Tailscale and Funnel configuration were not changed."
