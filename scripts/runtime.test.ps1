#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'runtime.ps1')
function Assert-True([bool]$Value,[string]$Message) { if (-not $Value) { throw $Message } }
function Assert-Rejected([scriptblock]$Action,[string]$Message) {
    $funnelRejected = $false
    try { & $Action } catch { $funnelRejected = $true }
    Assert-True $funnelRejected $Message
}
$funnelPath = 'D:\Fixture Folder\config.json'
Assert-True (Test-CommandArgument ('node "{0}"' -f $funnelPath) $funnelPath) 'Quoted space path must match.'
Assert-True (Test-CommandArgument 'node D:\fixture\config.json' 'D:\fixture\config.json') 'Exact unquoted argument must match.'
Assert-True (-not (Test-CommandArgument ('node "{0}.other"' -f $funnelPath) $funnelPath)) 'Adjacent configuration must not match.'
Assert-True (-not (Test-CommandArgument 'node D:\fixture\config.json.other' 'D:\fixture\config.json')) 'Unquoted suffix must not match.'
Assert-True (-not (Test-CommandArgument 'node D:\fixture\xconfig.json' 'config.json')) 'Embedded substring must not match.'
Assert-True (-not (Test-CommandArgument ('node {0}' -f $funnelPath) $funnelPath)) 'Unquoted split path must not match.'
$funnelUserSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$funnelFixtureContext = [pscustomobject]@{ PowerShell='fixture-pwsh.exe'; TaskArguments='fixture full arguments'; Runtime='D:\Fixture Folder' }
function New-TaskFixture {
    [pscustomobject]@{
        Principal=[pscustomobject]@{ UserId=$funnelUserSid; LogonType='Interactive'; RunLevel='Limited' }
        Triggers=@([pscustomobject]@{ UserId=$funnelUserSid; CimClass=[pscustomobject]@{ CimClassName='MSFT_TaskLogonTrigger' } })
        Actions=@([pscustomobject]@{ Execute=$funnelFixtureContext.PowerShell; Arguments=$funnelFixtureContext.TaskArguments; WorkingDirectory=$funnelFixtureContext.Runtime })
    }
}
Assert-BridgeTaskIdentity (New-TaskFixture) $funnelFixtureContext
$funnelFixture=New-TaskFixture; $funnelFixture.Principal.UserId='S-1-5-18'
Assert-Rejected { Assert-BridgeTaskIdentity $funnelFixture $funnelFixtureContext } 'SYSTEM task must not be treated as the current user task.'
$funnelFixture=New-TaskFixture; $funnelFixture.Triggers[0].UserId='S-1-5-18'
Assert-Rejected { Assert-BridgeTaskIdentity $funnelFixture $funnelFixtureContext } 'Another user trigger must not match.'
$funnelFixture=New-TaskFixture; $funnelFixture.Triggers[0].CimClass.CimClassName='MSFT_TaskBootTrigger'
Assert-Rejected { Assert-BridgeTaskIdentity $funnelFixture $funnelFixtureContext } 'Boot trigger must not match logon task.'
$funnelFixture=New-TaskFixture; $funnelFixture.Actions[0].Arguments += ' --other'
Assert-Rejected { Assert-BridgeTaskIdentity $funnelFixture $funnelFixtureContext } 'Changed action must not match.'
Write-Output 'Windows process argument and current-user task ownership checks passed.'
