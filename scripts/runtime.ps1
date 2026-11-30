# Shared runtime helpers. Dot-sourcing this file changes no processes or routes.
function Test-CommandArgument([string]$CommandLine,[string]$Argument) {
    if (-not $CommandLine -or -not $Argument) { return $false }
    $funnelEscaped = [regex]::Escape($Argument)
    $funnelToken = if ($Argument -match '\s') { '"' + $funnelEscaped + '"' } else { '(?:"' + $funnelEscaped + '"|' + $funnelEscaped + ')' }
    [regex]::IsMatch($CommandLine,('(?:^|\s)' + $funnelToken + '(?=\s|$)'),[Text.RegularExpressions.RegexOptions]::IgnoreCase)
}
function Get-AccountSid([string]$Account) {
    if (-not $Account) { throw 'Task account identity is missing.' }
    if ($Account -match '^S-\d-(?:\d+-)+\d+$') { return ([Security.Principal.SecurityIdentifier]::new($Account)).Value }
    ([Security.Principal.NTAccount]::new($Account)).Translate([Security.Principal.SecurityIdentifier]).Value
}
function Assert-BridgeTaskIdentity($Task,$Context) {
    $funnelCurrentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $funnelTriggers = @($Task.Triggers)
    if ((Get-AccountSid $Task.Principal.UserId) -ne $funnelCurrentSid -or
        [string]$Task.Principal.LogonType -ne 'Interactive' -or [string]$Task.Principal.RunLevel -ne 'Limited' -or
        $funnelTriggers.Count -ne 1 -or $funnelTriggers[0].CimClass.CimClassName -ne 'MSFT_TaskLogonTrigger' -or
        (Get-AccountSid $funnelTriggers[0].UserId) -ne $funnelCurrentSid -or
        @($Task.Actions).Count -ne 1 -or $Task.Actions[0].Execute -ne $Context.PowerShell -or
        $Task.Actions[0].Arguments -ne $Context.TaskArguments -or $Task.Actions[0].WorkingDirectory -ne $Context.Runtime) {
        throw 'Scheduled task belongs to another identity or deployment; nothing was changed.'
    }
}
function Read-BridgeContext([string]$ConfigPath) {
    $funnelConfigPath = (Get-Item -LiteralPath $ConfigPath -ErrorAction Stop).FullName
    $funnelConfig = Get-Content -LiteralPath $funnelConfigPath -Raw | ConvertFrom-Json
    if ($funnelConfig.port -lt 1024 -or $funnelConfig.port -gt 65535 -or $funnelConfig.staticAccessToken -notmatch '^[A-Za-z0-9_-]{32,}$') { throw 'Invalid gateway configuration.' }
    $funnelOrigin = [Uri]$funnelConfig.publicUrl
    if ($funnelOrigin.Scheme -ne 'https' -or -not $funnelOrigin.Host.EndsWith('.ts.net') -or $funnelOrigin.AbsolutePath -ne '/' -or $funnelOrigin.Query -or $funnelOrigin.Fragment -or $funnelOrigin.UserInfo -or -not $funnelOrigin.IsDefaultPort) { throw 'publicUrl must be the HTTPS origin of this Tailscale node.' }
    $funnelRuntime = Split-Path -Parent $funnelConfigPath
    $funnelExpectedState = [IO.Path]::GetFullPath((Join-Path $funnelRuntime 'session-state/sessions.private.json'))
    if ([IO.Path]::GetFullPath($funnelConfig.sessionStateFile) -ne $funnelExpectedState) { throw 'Session state must belong to this private runtime directory.' }
    $funnelHash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($funnelConfigPath.ToLowerInvariant()))).Substring(0,12)
    $funnelSupervisor = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot 'supervise.ps1'))
    [pscustomobject]@{
        Config = $funnelConfig; ConfigPath = $funnelConfigPath; Runtime = $funnelRuntime
        Server = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../bridge/server.cjs'))
        Supervisor = $funnelSupervisor
        Node = (Get-Command node -ErrorAction Stop).Source
        PowerShell = (Join-Path $PSHOME 'pwsh.exe')
        TaskArguments = ('-NoProfile -NonInteractive -WindowStyle Hidden -File "{0}" -ConfigPath "{1}"' -f $funnelSupervisor,$funnelConfigPath)
        Identity = $funnelHash; TaskName = ('DeepWrite Gemini Funnel-' + $funnelHash)
    }
}
function Find-BridgeProcess($Context) {
    $funnelListeners = @(Get-NetTCPConnection -LocalPort $Context.Config.port -State Listen -ErrorAction SilentlyContinue)
    if (-not $funnelListeners.Count) { return $null }
    if (@($funnelListeners | Where-Object LocalAddress -ne '127.0.0.1').Count -or @($funnelListeners.OwningProcess | Select-Object -Unique).Count -ne 1) { throw 'Port belongs to another service; nothing was stopped.' }
    $funnelCandidate = Get-CimInstance Win32_Process -Filter "ProcessId=$($funnelListeners[0].OwningProcess)"
    if ($funnelCandidate.ExecutablePath -ne $Context.Node -or -not (Test-CommandArgument $funnelCandidate.CommandLine $Context.Server) -or -not (Test-CommandArgument $funnelCandidate.CommandLine $Context.ConfigPath)) { throw 'Port belongs to another service; nothing was stopped.' }
    $funnelCandidate
}
function Find-SupervisorProcess($Context) {
    $funnelPidFile = Join-Path $Context.Runtime 'supervisor.pid'
    if (-not (Test-Path -LiteralPath $funnelPidFile)) { return $null }
    $funnelSavedPid = [IO.File]::ReadAllText($funnelPidFile).Trim()
    if ($funnelSavedPid -notmatch '^\d+$') { throw 'Invalid supervisor PID file; nothing was stopped.' }
    $funnelCandidate = Get-CimInstance Win32_Process -Filter "ProcessId=$funnelSavedPid" -ErrorAction SilentlyContinue
    if (-not $funnelCandidate) { return $null }
    if ($funnelCandidate.ExecutablePath -ne $Context.PowerShell -or -not (Test-CommandArgument $funnelCandidate.CommandLine $Context.Supervisor) -or -not (Test-CommandArgument $funnelCandidate.CommandLine $Context.ConfigPath)) { throw 'Saved supervisor PID belongs to another process; nothing was stopped.' }
    $funnelCandidate
}
function Find-BridgeTask($Context) {
    $funnelTask = Get-ScheduledTask -TaskName $Context.TaskName -ErrorAction SilentlyContinue
    if (-not $funnelTask) { return $null }
    Assert-BridgeTaskIdentity $funnelTask $Context
    $funnelTask
}
