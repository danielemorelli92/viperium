# Repeats the installations of a member's PC, one release over the other, and
# reads the page after each. Only for a throwaway Windows machine.
param([Parameter(Mandatory)][string[]]$Releases, [Parameter(Mandatory)][string]$Expected)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
$store = "$env:LOCALAPPDATA\io.github.danielemorelli92.viperium"
$program = "$env:LOCALAPPDATA\Viperium\viperium-desktop.exe"
$game = 'C:\Game\_forever_'
$work = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) 'viperium-history')

function Get-Window { Get-Process viperium-desktop -ErrorAction Ignore | Where-Object MainWindowTitle -eq 'Viperium' | Select-Object -First 1 }
function Get-Text {
    $window = Get-Window
    if (-not $window) { return }
    $root = [Windows.Automation.AutomationElement]::FromHandle($window.MainWindowHandle)
    $root.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name }
}

New-Item -ItemType Directory -Force "$game\Interface\AddOns", $store | Out-Null
$base = 'https://github.com/danielemorelli92/viperium/releases/download'
Invoke-WebRequest "$base/v$($Releases[0])/Viperium-$($Releases[0]).zip" -OutFile "$work\addon.zip"
Expand-Archive "$work\addon.zip" "$game\Interface\AddOns"
@{ folder = $game; started = $true } | ConvertTo-Json | Set-Content "$store\impostazioni.json" -Encoding utf8NoBOM
foreach ($release in $Releases) {
    Get-Process viperium-desktop -ErrorAction Ignore | Stop-Process -Force
    Invoke-WebRequest "$base/v$release/Viperium-Installer.exe" -OutFile "$work\$release.exe"
    Start-Process "$work\$release.exe" '/S' -Wait
    Start-Process $program
    Start-Sleep 8
    Get-Text | Out-Null
    Start-Sleep 14
    $text = @(Get-Text)
    # Only known labels: the page also names the Discord server.
    $seen = 'Copie di sicurezza', 'ID del server Discord', 'Aggiorna ora', 'Ultima ricerca', 'Non riesco', 'Avvia con il PC' |
        Where-Object { $label = $_; $text | Where-Object { $_ -like "*$label*" } }
    Write-Output "${release}: program $((Get-Item $program).VersionInfo.ProductVersion), page shows: $($seen -join ', ')"
}
if ($seen -notcontains $Expected) { throw "The page does not show: $Expected" }
