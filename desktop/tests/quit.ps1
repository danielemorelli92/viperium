# Installs a published release, uses the icon near the clock as a member would
# and checks that Esci ends the app. Only for a throwaway Windows machine.
param([Parameter(Mandatory)][string]$Release)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms
Add-Type -Namespace Win -Name Api -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string name, string title);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);
[DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, uint message, IntPtr w, IntPtr l);
'@
$store = "$env:LOCALAPPDATA\io.github.danielemorelli92.viperium"
$program = "$env:LOCALAPPDATA\Viperium\viperium-desktop.exe"
function Get-App { Get-Process viperium-desktop -ErrorAction Ignore }
function Get-Window { Get-App | Where-Object MainWindowTitle -eq 'Viperium' }
function Show-State([string]$Step) { Write-Output "${Step}: processes $(@(Get-App).Id -join ','), window $([bool](Get-Window))" }

$setup = Join-Path ([IO.Path]::GetTempPath()) 'viperium-quit.exe'
Invoke-WebRequest "https://github.com/danielemorelli92/viperium/releases/download/v$Release/Viperium-Installer.exe" -OutFile $setup
Start-Process $setup '/S' -Wait
New-Item -ItemType Directory -Force 'C:\Game\_forever_\Interface\AddOns', $store | Out-Null
@{ folder = 'C:\Game\_forever_'; started = $true } | ConvertTo-Json | Set-Content "$store\impostazioni.json" -Encoding utf8NoBOM

foreach ($closed in $true, $false) {
    Start-Process $program
    Start-Sleep 8
    Show-State 'started'
    if ($closed) {
        (Get-Window).CloseMainWindow() | Out-Null
        Start-Sleep 3
        Show-State 'closed with X'
        Start-Process $program
        Start-Sleep 4
        Show-State 'opened again'
        (Get-Window).CloseMainWindow() | Out-Null
        Start-Sleep 3
    }
    $tray = [Win.Api]::FindWindowEx(0, 0, 'tray_icon_app', $null)
    [Win.Api]::PostMessage($tray, 6002, 0, 0x205) | Out-Null
    Start-Sleep 2
    # The second line of the menu.
    [Windows.Forms.SendKeys]::SendWait('{DOWN}{DOWN}{ENTER}')
    Start-Sleep 4
    Show-State "Esci, window closed before: $closed, icon $tray"
    if (Get-App) { throw 'Esci left the app running' }
}
