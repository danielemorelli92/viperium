# Installs a published release of the app and waits for it to move to a newer
# one, as on a member's PC. `silent` turns on the option that needs no click and
# closes the window. `Setup` starts from another installer instead of the
# published one. `over` tries a version before it is published: the installer
# `Next` runs as the updater of the app would run it, without the download.
# Only for a throwaway Windows machine.
param([Parameter(Mandatory)][string]$Release, [ValidateSet('silent', 'button', 'over')][string]$Mode, [string]$Setup, [string]$Next)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes

$store = "$env:LOCALAPPDATA\io.github.danielemorelli92.viperium"
$program = "$env:LOCALAPPDATA\Viperium\viperium-desktop.exe"
$game = 'C:\Game\_forever_'
$base = "https://github.com/danielemorelli92/viperium/releases/download/v$Release"
$work = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) "viperium-$Release")
function Get-AppVersion { (Get-Item $program).VersionInfo.ProductVersion }
# A hidden app still owns a small window of the system tray.
function Get-Window { Get-App | Where-Object { $_.MainWindowHandle -and $_.MainWindowTitle -eq 'Viperium' } | Select-Object -First 1 }
function Get-App { Get-Process viperium-desktop -ErrorAction Ignore }

# The controls of the page whose name contains the text.
function Find-Control([string]$Text) {
    $app = Get-Window
    if (-not $app) { return }
    $root = [Windows.Automation.AutomationElement]::FromHandle($app.MainWindowHandle)
    $root.FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -like "*$Text*" }
}

if ($Setup) { Copy-Item $Setup "$work\setup.exe" }
else { Invoke-WebRequest "$base/Viperium-Installer.exe" -OutFile "$work\setup.exe" }
Invoke-WebRequest "$base/Viperium-$Release.zip" -OutFile "$work\addon.zip"
Start-Process "$work\setup.exe" '/S' -Wait
New-Item -ItemType Directory -Force "$game\Interface\AddOns", $store | Out-Null
Expand-Archive "$work\addon.zip" "$game\Interface\AddOns"
# A new app comes out in a trial first.
@{ folder = $game; started = $true; trials = $true; app_updates = $Mode -eq 'silent' } | ConvertTo-Json | Set-Content "$store\impostazioni.json" -Encoding utf8NoBOM
$before = Get-AppVersion
Write-Output "installed $before"

Start-Process $program
$clicked = $false
foreach ($turn in 1..30) {
    Start-Sleep 5
    if ($Mode -eq 'silent' -and $turn -eq 5) {
        Write-Output "window closed: $((Get-Window).CloseMainWindow())"
    }
    if ($Mode -eq 'button' -and -not $clicked) {
        $button = Find-Control 'Aggiorna ora' | Where-Object { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Button' } | Select-Object -First 1
        if ($button) {
            $button.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
            $clicked = $true
            Write-Output "button pressed after $($turn * 5) s"
        }
    }
    if ($Mode -eq 'over' -and $turn -eq 6) {
        # What the app leaves for its next start, then the arguments of its updater.
        $expected = (Get-Item $Next).VersionInfo.ProductVersion.Trim()
        Set-Content "$store\app-aggiornata" $expected -NoNewline
        $files = (Get-ChildItem "$game\Interface\AddOns\Viperium" -Recurse -File).Count
        $settings = Get-Content "$store\impostazioni.json" -Raw | ConvertFrom-Json
        Start-Process $Next '/S', '/UPDATE', '/R', '/ARGS'
        Get-App | Stop-Process
        Write-Output "installer of $expected started, addon of $files files"
    }
    $now = Get-AppVersion
    if ($Mode -eq 'silent' -and $turn -lt 5 -and $now -ne $before) { throw 'The app updated while its window was open' }
    Write-Output "$($turn * 5) s: version $now, processes $(@(Get-App).Count)"
    if ($now -ne $before -and (Get-App)) {
        Start-Sleep 8
        $shown = [bool](Get-Window)
        Write-Output "updated to $now, window open: $shown, titles: $((Get-App).MainWindowTitle -join '|')"
        if ($shown -ne ($Mode -ne 'silent')) { throw 'The window is not as expected after the update' }
        if ($Mode -eq 'over') {
            if ($now -ne $expected) { throw "Installed $now instead of $expected" }
            # Time for the first check of the new app.
            Start-Sleep 45
            if (-not (Get-App)) { throw 'The new app stopped' }
            Find-Control 'Viperium' | ForEach-Object { Write-Output "shown: $($_.Current.Name)" }
            Get-ChildItem "$game\Interface\AddOns" | ForEach-Object { Write-Output "$($_.Name): $(@(Get-ChildItem $_ -Recurse -File).Count) files" }
            $kept = Get-Content "$store\impostazioni.json" -Raw | ConvertFrom-Json
            if ($kept.folder -ne $settings.folder -or $kept.started -ne $settings.started) { throw 'The settings changed' }
            if ((Get-ChildItem "$game\Interface\AddOns\Viperium" -Recurse -File).Count -lt $files) { throw 'The addon lost files' }
        }
        else {
            # The new app splits the addon in two at its first check, with the game closed.
            foreach ($wait in 1..24) {
                if (Test-Path "$game\Interface\AddOns\ViperiumDB\ViperiumDB.toc") { break }
                Start-Sleep 5
            }
            Start-Sleep 5
            foreach ($folder in Get-ChildItem "$game\Interface\AddOns") {
                $line = Get-Content "$folder\*.toc" | Where-Object { $_ -like '## Version*' }
                Write-Output "$($folder.Name): $(@(Get-ChildItem $folder -Recurse -File).Count) files, $line"
            }
            if (-not (Test-Path "$game\Interface\AddOns\ViperiumDB\ViperiumDB.toc")) { throw 'ViperiumDB did not arrive' }
            if (Test-Path "$game\Interface\AddOns\Viperium_Dati") { throw 'The old data folder is still there' }
        }
        exit 0
    }
}
Find-Control 'aggiornamento' | ForEach-Object { Write-Output "shown: $($_.Current.Name)" }
throw 'The app did not update'
