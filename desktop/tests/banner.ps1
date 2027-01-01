# Starts the built app with a new version that waits, while a window that fills the
# screen stands for the game: the notice must come over it and leave it the focus
# and the clicks. Only for a throwaway Windows machine.
param([Parameter(Mandatory)][string]$Program, [string]$Pictures)
$ErrorActionPreference = 'Stop'
. $PSScriptRoot/window.ps1
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class Screen32 {
    public struct Area { public int Left, Top, Right, Bottom; }
    public struct Spot { public int X, Y; }
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string kind, string title);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr window, System.Text.StringBuilder text, int most);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Area area);
    [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(Spot spot);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
}
'@
$store = "$env:LOCALAPPDATA\io.github.danielemorelli92.viperium"
$game = 'C:\Banner\_forever_'
$addon = "$game\Interface\AddOns\Viperium"
New-Item -ItemType Directory -Force $addon, $store | Out-Null
Set-Content "$addon\Viperium.toc" '## Version: 3.147.0'

# Windows PowerShell still makes programs; the new one does not.
$source = @'
using System.Drawing; using System.Windows.Forms;
public static class Game { [System.STAThread] public static void Main() {
    Application.Run(new Form { Text = "Il gioco", FormBorderStyle = FormBorderStyle.None, WindowState = FormWindowState.Maximized, BackColor = Color.DarkOliveGreen });
} }
'@
Set-Content C:\Banner\game.cs $source
powershell.exe -NoProfile -Command "Add-Type -Path C:\Banner\game.cs -ReferencedAssemblies System.Windows.Forms, System.Drawing -OutputType WindowsApplication -OutputAssembly '$game\WowForever.exe'"

function Get-Banner {
    $window = [Screen32]::FindWindow([NullString]::Value, 'Viperium: nuova versione')
    if ($window -ne [IntPtr]::Zero -and [Screen32]::IsWindowVisible($window)) { $window }
}
# Every change of the window in front, until the notice has been there for a while.
function Watch-Front([int]$Seconds) {
    $last, $end, $shown = $null, (Get-Date).AddSeconds($Seconds), $null
    while ((Get-Date) -lt $end -and -not ($shown -and ((Get-Date) - $shown).TotalSeconds -gt 3)) {
        $front = [Screen32]::GetForegroundWindow()
        if ($front -ne $last) {
            $process, $text = [uint32]0, [Text.StringBuilder]::new(200)
            [Screen32]::GetWindowThreadProcessId($front, [ref]$process) | Out-Null
            [Screen32]::GetWindowText($front, $text, 200) | Out-Null
            Write-Host "$(Get-Date -Format 'ss.fff') in front: $front $((Get-Process -Id $process -ErrorAction Ignore).ProcessName) '$text', notice: $(Get-Banner)"
            $last = $front
        }
        if (-not $shown -and (Get-Banner)) { $shown = Get-Date; Write-Host "$(Get-Date -Format 'ss.fff') the notice is there" }
        Start-Sleep -Milliseconds 30
    }
}
function Test-Banner([bool]$Restart) {
    $case = if ($Restart) { 'restart' } else { 'reload' }
    @{ folder = $game; started = $true; autostart = $false; features = @{ updates = $false } } | ConvertTo-Json | Set-Content "$store\impostazioni.json" -Encoding utf8NoBOM
    @{ update = @{ at = 1; version = '3.147.0'; notes = @(); reload = $true; restart = $Restart; told = $false } } | ConvertTo-Json -Depth 4 | Set-Content "$store\memoria.json" -Encoding utf8NoBOM
    $playing = Start-Process "$game\WowForever.exe" -PassThru
    $window = Wait-For 'the window of the game' { $playing.Refresh(); $playing.MainWindowHandle }
    $app = Start-Process $Program '--background' -PassThru
    [Screen32]::SetForegroundWindow($window) | Out-Null
    Write-Host "the game is $window"
    Watch-Front 60
    $banner = Wait-For "the notice: $case" { Get-Banner } 1
    $since = Get-Date
    Save-Picture "banner-$case"
    if ([Screen32]::GetForegroundWindow() -ne $window) { throw 'The notice took the focus from the game' }
    $area, $screen = [Screen32+Area]::new(), [Screen32+Area]::new()
    [Screen32]::GetWindowRect($banner, [ref]$area) | Out-Null
    [Screen32]::GetWindowRect($window, [ref]$screen) | Out-Null
    Write-Host "notice at $($area.Left),$($area.Top) to $($area.Right),$($area.Bottom) of $($screen.Right)x$($screen.Bottom)"
    if ([Math]::Abs(($area.Left + $area.Right) - ($screen.Left + $screen.Right)) -gt 4 -or $area.Top -lt $screen.Top) { throw 'The notice is not in its place' }
    # Its words really drawn, in the gold of the title.
    $picture = [Drawing.Bitmap]::new($area.Right - $area.Left, $area.Bottom - $area.Top)
    [Drawing.Graphics]::FromImage($picture).CopyFromScreen($area.Left, $area.Top, 0, 0, $picture.Size)
    $gold = 0
    foreach ($x in 80..($picture.Width - 2)) { foreach ($y in 2..($picture.Height - 2)) {
        $dot = $picture.GetPixel($x, $y)
        if ([Math]::Abs($dot.R - 230) + [Math]::Abs($dot.G - 201) + [Math]::Abs($dot.B - 138) -lt 40) { $gold++ }
    } }
    $words = [Windows.Automation.AutomationElement]::FromHandle($banner).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name }
    Write-Host "gold dots $gold, words: $($words -join ' | ')"
    if ($gold -lt 200) { throw 'The notice is empty' }
    $spot = [Screen32+Spot]@{ X = ($area.Left + $area.Right) / 2; Y = ($area.Top + $area.Bottom) / 2 }
    if ([Screen32]::WindowFromPoint($spot) -ne $window) { throw 'The notice takes the clicks of the game' }
    Wait-For 'the notice goes away' { -not (Get-Banner) } | Out-Null
    Write-Host "shown for $([int]((Get-Date) - $since).TotalSeconds) s"
    Start-Sleep 12
    if (Get-Banner) { throw 'The notice came twice' }
    if ($app.HasExited) { throw 'The app stopped with the notice' }
    if (-not (Get-Content "$store\memoria.json" -Raw | ConvertFrom-Json).update.told) { throw 'The notice would come again' }
    Stop-Process $app, $playing
    $app.WaitForExit()
}
Test-Banner $false
Test-Banner $true
Remove-Item "$store\impostazioni.json", "$store\memoria.json"
