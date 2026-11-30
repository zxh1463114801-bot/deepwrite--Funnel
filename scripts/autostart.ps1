#Requires -Version 7.0
param([string]$ConfigPath = (Join-Path $PSScriptRoot '../runtime/config.json'))
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Windows and PowerShell 7 are required.' }
. (Join-Path $PSScriptRoot 'runtime.ps1')
$funnelContext = Read-BridgeContext $ConfigPath
$funnelExisting = Find-BridgeTask $funnelContext
if (-not $funnelExisting) {
    $funnelUser = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $funnelAction = New-ScheduledTaskAction -Execute $funnelContext.PowerShell -Argument $funnelContext.TaskArguments -WorkingDirectory $funnelContext.Runtime
    $funnelTrigger = New-ScheduledTaskTrigger -AtLogOn -User $funnelUser
    $funnelPrincipal = New-ScheduledTaskPrincipal -UserId $funnelUser -LogonType Interactive -RunLevel Limited
    $funnelSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $funnelContext.TaskName -Action $funnelAction -Trigger $funnelTrigger -Principal $funnelPrincipal -Settings $funnelSettings -Description 'Supervise this local DeepWrite gateway at current-user logon; Tailscale service and Funnel are managed separately.' | Out-Null
} else {
    Enable-ScheduledTask -TaskName $funnelContext.TaskName | Out-Null
}
Start-ScheduledTask -TaskName $funnelContext.TaskName
Write-Output "Current-user logon task registered and started: $($funnelContext.TaskName)"
Write-Output 'This does not start DeepWrite or modify Tailscale, DNS, Funnel, or key-expiry settings.'
