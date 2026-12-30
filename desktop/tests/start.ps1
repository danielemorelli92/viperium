# Starts the built app with saved settings and reads whether it starts with
# Windows. Only for a throwaway Windows machine.
param([Parameter(Mandatory)][string]$Program)
$ErrorActionPreference = 'Stop'
$store = "$env:LOCALAPPDATA\io.github.danielemorelli92.viperium"
# The machine of GitHub runs as administrator, a member's PC does not.
$run = 'HKCU:', 'HKLM:' | ForEach-Object { "$_\Software\Microsoft\Windows\CurrentVersion\Run" }
New-Item -ItemType Directory -Force 'C:\Game\_forever_\Interface\AddOns', $store | Out-Null

function Test-Start([hashtable]$Settings, [bool]$Expected, [string]$Case) {
    Remove-ItemProperty $run Viperium -ErrorAction Ignore
    (@{ folder = 'C:\Game\_forever_' } + $Settings) | ConvertTo-Json | Set-Content "$store\impostazioni.json" -Encoding utf8NoBOM
    $app = Start-Process $Program '--background' -PassThru
    Start-Sleep 6
    $command = (Get-ItemProperty $run -ErrorAction Ignore).Viperium | Where-Object { $_ }
    if ($app.HasExited) { throw "${Case}: the app stopped" }
    Stop-Process $app
    $app.WaitForExit()
    if ([bool]$command -ne $Expected) { throw "${Case}: starts with Windows: '$command'" }
    if ($command -and $command -notlike '*--background*') { throw "${Case}: it would open the window: $command" }
    Write-Output "ok: $Case"
}
Test-Start @{ started = $true } $true 'on by default, also after installing the app again'
Test-Start @{ started = $true; autostart = $false } $false 'stays off for who turned it off'
Test-Start @{ started = $false } $false 'nothing before the first installation'
