#Requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot '../runtime/config.json'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'runtime.ps1')
$funnelContext = Read-BridgeContext $ConfigPath
$funnelMutex = [Threading.Mutex]::new($false,('Local\DeepWriteGeminiFunnel-' + $funnelContext.Identity))
$funnelOwnsMutex = $false
try {
    try { $funnelOwnsMutex = $funnelMutex.WaitOne(0,$false) } catch [Threading.AbandonedMutexException] { $funnelOwnsMutex = $true }
    if (-not $funnelOwnsMutex) { exit 0 }
    [IO.File]::WriteAllText((Join-Path $funnelContext.Runtime 'supervisor.pid'),[string]$PID)
    while ($true) {
        try { & (Join-Path $PSScriptRoot 'start.ps1') -ConfigPath $funnelContext.ConfigPath | Out-Null }
        catch { Add-Content -LiteralPath (Join-Path $funnelContext.Runtime 'supervisor.log') -Value ((Get-Date -Format o) + ' Gateway start/check failed; inspect configuration, port ownership and private server.stderr.log.') }
        Start-Sleep -Seconds 15
    }
} finally {
    if ($funnelOwnsMutex) { $funnelMutex.ReleaseMutex() }
    $funnelMutex.Dispose()
}
