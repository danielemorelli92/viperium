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
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Area area);
    [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(Spot spot);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint what, int x, int y, uint data, UIntPtr extra);
    [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr window, uint which);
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
# Once the game is in front nothing may take its place, not even for a moment,
# until the notice has been there for a second and a half.
function Watch-Front([IntPtr]$Game) {
    $end, $played, $shown = (Get-Date).AddSeconds(60), $false, $null
    while ((Get-Date) -lt $end -and -not ($shown -and ((Get-Date) - $shown).TotalSeconds -gt 1.5)) {
        $front = [Screen32]::GetForegroundWindow()
        if ($front -eq $Game) { $played = $true }
        elseif ($played) {
            $process = [uint32]0
            [Screen32]::GetWindowThreadProcessId($front, [ref]$process) | Out-Null
            throw "The game lost the focus to window $front of $((Get-Process -Id $process -ErrorAction Ignore).ProcessName)"
        }
        if (-not $shown -and (Get-Banner)) { $shown = Get-Date }
        Start-Sleep -Milliseconds 20
    }
}
function Test-Banner([bool]$Restart) {
    $case = if ($Restart) { 'restart' } else { 'reload' }
    @{ folder = $game; started = $true; autostart = $false; features = @{ updates = $false } } | ConvertTo-Json | Set-Content "$store\impostazioni.json" -Encoding utf8NoBOM
    @{ update = @{ at = 1; version = '3.147.0'; notes = @(); reload = $true; restart = $Restart; told = $false } } | ConvertTo-Json -Depth 4 | Set-Content "$store\memoria.json" -Encoding utf8NoBOM
    $playing = Start-Process "$game\WowForever.exe" -PassThru
    $window = Wait-For 'the window of the game' { $playing.Refresh(); if ($playing.MainWindowHandle -ne [IntPtr]::Zero) { $playing.MainWindowHandle } }
    $app = Start-Process $Program '--background' -PassThru
    [Screen32]::SetForegroundWindow($window) | Out-Null
    Watch-Front $window
    $banner = Wait-For "the notice: $case" { Get-Banner } 1
    $since = Get-Date
    if ([Screen32]::GetForegroundWindow() -ne $window) { throw 'The notice took the focus from the game' }
    $area, $screen = [Screen32+Area]::new(), [Screen32+Area]::new()
    [Screen32]::GetWindowRect($banner, [ref]$area) | Out-Null
    [Screen32]::GetWindowRect($window, [ref]$screen) | Out-Null
    Write-Host "notice at $($area.Left),$($area.Top) to $($area.Right),$($area.Bottom) of $($screen.Right)x$($screen.Bottom)"
    $middle = $screen.Left + 0.4 * ($screen.Right - $screen.Left)
    if ([Math]::Abs(($area.Left + $area.Right) / 2 - $middle) -gt 2 -or $area.Top -ne $screen.Top) { throw 'The notice is not in its place' }
    if ($area.Bottom - $area.Top -gt 30) { throw 'The notice is too high' }
    # Its words really drawn, in the gold of the title. On a slow machine the page
    # comes a little after its window.
    $picture = [Drawing.Bitmap]::new($area.Right - $area.Left, $area.Bottom - $area.Top)
    $end = (Get-Date).AddSeconds(2)
    do {
        [Drawing.Graphics]::FromImage($picture).CopyFromScreen($area.Left, $area.Top, 0, 0, $picture.Size)
        $gold = 0
        foreach ($x in 25..($picture.Width - 2)) { foreach ($y in 2..($picture.Height - 2)) {
            $dot = $picture.GetPixel($x, $y)
            if ([Math]::Abs($dot.R - 230) + [Math]::Abs($dot.G - 201) + [Math]::Abs($dot.B - 138) -lt 40) { $gold++ }
        } }
    } while ($gold -lt 60 -and (Get-Date) -lt $end)
    $corner = $picture.GetPixel(0, $picture.Height - 1)
    Write-Host "corner $($corner.R),$($corner.G),$($corner.B), inside $($picture.GetPixel(12, 12).R)"
    if ($corner.G -lt 90) { throw 'The corners are not cut' }
    Write-Host "gold dots $gold"
    if ($gold -lt 60) { throw 'The notice is empty' }
    $spot = [Screen32+Spot]@{ X = ($area.Left + $area.Right) / 2; Y = ($area.Top + $area.Bottom) / 2 }
    if ([Screen32]::WindowFromPoint($spot) -ne $window) { throw 'The notice takes the clicks of the game' }
    if (-not $Restart) {
        # Slow, so after what must be seen in the few seconds of the notice.
        Save-Picture 'banner-reload'
        $words = [Windows.Automation.AutomationElement]::FromHandle($banner).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { $_.Current.Name }
        Write-Host "words: $($words -join ' | ')"
    } else {
        # The X closes it at once; a button already down when the mouse gets there does not.
        $x, $y = ($area.Right - 15), $spot.Y
        [Screen32]::SetCursorPos($spot.X, $y) | Out-Null
        [Screen32]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 100
        [Screen32]::SetCursorPos($x, $y) | Out-Null
        Start-Sleep -Milliseconds 100
        [Screen32]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 300
        if (-not (Get-Banner)) { throw 'A drag from the game closed the notice' }
        $under = [Screen32]::GetAncestor([Screen32]::WindowFromPoint([Screen32+Spot]@{ X = $x; Y = $y }), 2)
        if ($under -ne $banner) { throw 'The X lets the click through' }
        Save-Picture 'banner-close'
        [Screen32]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 80
        if ([Screen32]::GetForegroundWindow() -ne $window) { throw 'The X took the focus from the game' }
        [Screen32]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 500
        if (Get-Banner) { throw 'The X does not close the notice' }
        if ([Screen32]::GetForegroundWindow() -ne $window) { throw 'The X took the focus from the game' }
        Write-Host 'ok: the X closes it and the game keeps the focus'
    }
    Wait-For 'the notice goes away' { -not (Get-Banner) } | Out-Null
    Write-Host "shown for $([int]((Get-Date) - $since).TotalSeconds) s"
    Start-Sleep 12
    if (Get-Banner) { throw 'The notice came twice' }
    if ($app.HasExited) { throw 'The app stopped with the notice' }
    if (-not (Get-Content "$store\memoria.json" -Raw | ConvertFrom-Json).update.told) { throw 'The notice would come again' }
    Stop-Process $app, $playing
    $app.WaitForExit()
}
# The first picture is the slowest: not while the notice is shown.
Save-Picture 'banner-before'
Test-Banner $false
Test-Banner $true
Remove-Item "$store\impostazioni.json", "$store\memoria.json"
