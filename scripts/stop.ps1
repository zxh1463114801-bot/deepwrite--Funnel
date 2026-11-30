#Requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot '../runtime/config.json'),[switch]$DisableAutostart)
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Windows and PowerShell 7 are required.' }
. (Join-Path $PSScriptRoot 'runtime.ps1')
$funnelContext = Read-BridgeContext $ConfigPath
# Validate all identities before any mutation. Never stop other gateways/services.
$funnelTask = Find-BridgeTask $funnelContext
$funnelSupervisor = Find-SupervisorProcess $funnelContext
$funnelBridge = Find-BridgeProcess $funnelContext
if ($funnelTask) {
    if ($DisableAutostart) { Disable-ScheduledTask -TaskName $funnelContext.TaskName | Out-Null }
    if ($funnelTask.State -eq 'Running') { Stop-ScheduledTask -TaskName $funnelContext.TaskName }
}
foreach ($funnelOwned in @($funnelSupervisor,$funnelBridge)) {
    if ($funnelOwned -and (Get-Process -Id $funnelOwned.ProcessId -ErrorAction SilentlyContinue)) { Stop-Process -Id $funnelOwned.ProcessId -ErrorAction Stop }
}
Write-Output 'Stopped this gateway and supervisor only. DeepWrite, Tailscale, Funnel publishing and other gateways remain running.'
if ($DisableAutostart) { Write-Output 'This deployment automatic startup is disabled.' }
