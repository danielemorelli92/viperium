# Installs the package of the Store beside the app from GitHub and does what a
# member does. Without a package it takes the app that the Store gives today and
# goes on with the versions of the addon. Only for a throwaway Windows machine.
param([string]$Package, [Parameter(Mandatory)][string]$Installer, [string]$Pictures)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing

$name = 'DanieleMorelli.Viperium'
$id = 'io.github.danielemorelli92.viperium'
$game = 'C:\World of Warcraft\_forever_'
$uninstall = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Viperium'
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'

function Wait-For([string]$What, [scriptblock]$Test, [int]$Seconds = 40) {
    foreach ($turn in 1..($Seconds * 2)) {
        $found = & $Test
        if ($found) { Write-Host "ok: $What"; return $found }
        Start-Sleep -Milliseconds 500
    }
    Save-Picture 'failed'
    Get-Names | ForEach-Object { Write-Host "shown: $_" }
    throw "Not seen: $What"
}
function Get-Store { Get-Process Viperium -ErrorAction Ignore }
function Get-Window { Get-Store | Where-Object { $_.MainWindowHandle -and $_.MainWindowTitle -eq 'Viperium' } | Select-Object -First 1 }
function Get-Controls {
    $app = Get-Window
    if (-not $app) { return }
    [Windows.Automation.AutomationElement]::FromHandle($app.MainWindowHandle).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)
}
function Get-Names { Get-Controls | ForEach-Object { $_.Current.Name } | Where-Object { $_ } }
function Find-Text([string]$Text) { Get-Names | Where-Object { $_ -like "*$Text*" } | Select-Object -First 1 }
function Find-Button([string]$Text) {
    Get-Controls | Where-Object { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Button' -and $_.Current.Name -like "*$Text*" } | Select-Object -First 1
}
function Invoke-Button([string]$Text) {
    $button = Wait-For "button $Text" { Find-Button $Text }
    $button.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
}
function Find-Switch([string]$Text) {
    $pattern = $null
    foreach ($control in Get-Controls) {
        if ($control.Current.Name -eq $Text -and $control.TryGetCurrentPattern([Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) { return $pattern }
    }
}
function Save-Picture([string]$File) {
    if (-not $Pictures) { return }
    try {
        New-Item -ItemType Directory -Force $Pictures | Out-Null
        $area = [Windows.Forms.SystemInformation]::VirtualScreen
        $picture = [Drawing.Bitmap]::new($area.Width, $area.Height)
        [Drawing.Graphics]::FromImage($picture).CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
        $picture.Save((Join-Path (Resolve-Path $Pictures) "$File.png"))
    } catch { Write-Host "no picture: $_" }
}
function Install-Store {
    if ($Package) { Add-AppxPackage $signed }
    else { winget install 9NP2CBH1TT96 --source msstore --accept-source-agreements --accept-package-agreements --disable-interactivity | Select-Object -Last 1 }
    Write-Host "installed $((Get-AppxPackage $name).PackageFullName)"
}
function Get-Addon([string]$Folder = 'Viperium') {
    $toc = "$game\Interface\AddOns\$Folder\$Folder.toc"
    if (Test-Path $toc) { [regex]::Match((Get-Content $toc -Raw), '(?m)^## Version: ([\d.]+)').Groups[1].Value }
}
function Start-Store { Start-Process "shell:AppsFolder\$((Get-AppxPackage $name).PackageFamilyName)!Viperium" }

if ($Package) {
    # The Store signs the package; here a certificate made on the spot does.
    $signed = Join-Path ([IO.Path]::GetTempPath()) 'signed.msix'
    Copy-Item $Package $signed
    $publisher = ([xml](Get-Content "$PSScriptRoot\..\store\AppxManifest.xml" -Raw)).Package.Identity.Publisher
    $certificate = New-SelfSignedCertificate -Type Custom -Subject $publisher -KeyUsage DigitalSignature -CertStoreLocation Cert:\CurrentUser\My `
        -TextExtension '2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}'
    $public = Export-Certificate -Cert $certificate -FilePath "$signed.cer"
    Import-Certificate $public.FullName -CertStoreLocation Cert:\LocalMachine\TrustedPeople | Out-Null
    $tool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\signtool.exe" | Select-Object -Last 1
    & $tool sign /fd SHA256 /sha1 $certificate.Thumbprint $signed | Out-Null
}

# A member who already uses the app from GitHub, open near the clock.
$addon = "$game\Interface\AddOns\Viperium"
New-Item -ItemType Directory -Force $addon, "$env:LOCALAPPDATA\$id" | Out-Null
Set-Content "$addon\Viperium.toc" '## Version: 3.0.0'
Start-Process $Installer '/S' -Wait
@{ folder = $game; started = $true; lead = 60; features = @{ updates = $false; reminders = $true } } |
    ConvertTo-Json | Set-Content "$env:LOCALAPPDATA\$id\impostazioni.json" -Encoding utf8NoBOM
$old = (Get-ItemProperty $uninstall).UninstallString.Trim('"')
Start-Process (Join-Path (Split-Path $old) 'viperium-desktop.exe') '--background'
Wait-For 'the app from GitHub is open' { Get-Process viperium-desktop -ErrorAction Ignore } | Out-Null

Install-Store
Start-Store
Wait-For 'the app of the Store opens beside it' { Get-Window } | Out-Null
Wait-For 'it offers to replace the other' { Find-Text 'Una sola app Viperium' } | Out-Null
Save-Picture 'replace'
Invoke-Button 'Togli la vecchia'
Wait-For 'the home page opens' { Find-Text 'Prossimo evento' } | Out-Null
Save-Picture 'home'
Invoke-Button 'Eventi'
$reminders = Wait-For 'the switch of the reminders' { Find-Switch 'Promemoria degli eventi' }
if ($reminders.Current.ToggleState -ne 'On') { throw 'The settings did not come along' }
Save-Picture 'events'
Invoke-Button 'Opzioni'
Wait-For 'the Store looks after the app' { Find-Button 'Aggiornamenti nello Store' } | Out-Null
if (Find-Text 'Per gli ufficiali') { throw 'The hidden features are shown' }
Save-Picture 'options'
Invoke-Button 'Gruppo Telegram'
Wait-For 'the browser opens the channel' { Get-Process msedge, chrome, firefox -ErrorAction Ignore } | Out-Null
Get-Process msedge, chrome, firefox -ErrorAction Ignore | Stop-Process -Force
Wait-For 'the old app is gone' { -not (Test-Path $old) -and -not (Get-Process viperium-desktop -ErrorAction Ignore) } | Out-Null
Wait-For 'Windows no longer lists the old app' { -not (Test-Path $uninstall) } 10 | Out-Null
Wait-For 'the old app no longer starts with the PC' { -not (Get-ItemProperty $run -ErrorAction Ignore).Viperium } 10 | Out-Null

$state = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\' +
    "$((Get-AppxPackage $name).PackageFamilyName)\ViperiumAvvio"
Wait-For 'it starts with the PC' { (Get-ItemProperty $state -ErrorAction Ignore).State -eq 2 } 10 | Out-Null

(Get-Window).CloseMainWindow() | Out-Null
Wait-For 'the window closes' { -not (Get-Window) } | Out-Null
Start-Sleep 2
if (-not (Get-Store)) { throw 'The app did not stay near the clock' }
Write-Host 'ok: it stays near the clock'
Start-Store
Wait-For 'the second start opens the same app' { Get-Window } | Out-Null
# The second process hands over to the first one, then ends.
Wait-For 'only one copy keeps running' { @(Get-Store).Count -eq 1 } 10 | Out-Null

Remove-AppxPackage (Get-AppxPackage $name).PackageFullName
Wait-For 'Windows removes it' { -not (Get-AppxPackage $name) -and -not (Get-Store) } | Out-Null

# Who never had the app, as who certifies it for the Store: the folder of the
# game is enough. A build without the update key installs nothing; with it, the
# addon lands in the real folder of the game, not in a copy kept for the package.
Remove-Item $addon -Recurse
if (-not $Package) {
    # Some members keep the game on another disk, a few folders down.
    Remove-Item 'C:\World of Warcraft' -Recurse
    $game = 'D:\Giochi\Blizzard\World of Warcraft\_forever_'
    $addon = "$game\Interface\AddOns\Viperium"
    New-Item -ItemType Directory $game | Out-Null
}
Install-Store
Start-Store
Wait-For 'the first screen finds the game' { Find-Text $game } | Out-Null
Wait-For 'nothing is offered to replace' { -not (Find-Text 'Una sola app Viperium') } 5 | Out-Null
Save-Picture 'first'
if (-not $Package -or $env:VIPERIUM_UPDATE_PUBKEY) {
    Invoke-Button 'Installa'
    Wait-For 'the addon is installed' { Test-Path "$addon\Viperium.toc" } 120 | Out-Null
    Invoke-Button 'Opzioni'
    $discord = Wait-For 'the switch of Discord' { Find-Switch 'Chi è su Discord' }
    if ($discord.Current.ToggleState -ne 'Off') { throw 'Discord is read before the user asks' }
    Write-Host 'ok: Discord waits for the user'
    Save-Picture 'installed'
}
if (-not $Package) {
    $releases = Invoke-RestMethod 'https://api.github.com/repos/danielemorelli92/viperium/releases?per_page=100' | ForEach-Object { $_ }
    $stable, $newest = ($releases | Where-Object { -not $_.prerelease }), $releases |
        ForEach-Object { $_ | ForEach-Object { [version]$_.tag_name.TrimStart('v') } | Sort-Object | Select-Object -Last 1 }
    Wait-For "the stable addon $stable, in two folders" { (Get-Addon) -eq $stable -and (Get-Addon ViperiumDB) -eq $stable } | Out-Null
    (Wait-For 'the switch of the trials' { Find-Switch 'Versioni di prova' }).Toggle()
    Wait-For "the newest addon $newest" { (Get-Addon) -eq $newest -and (Get-Addon ViperiumDB) -eq $newest } 180 | Out-Null
    Save-Picture 'trials'

    # The access with Discord up to its page; then the browser comes back with a no.
    Invoke-Button 'Discord'
    Save-Picture 'discord'
    Invoke-Button 'Accedi con Discord'
    $address = Wait-For 'the browser opens the page of Discord' {
        Get-CimInstance Win32_Process | ForEach-Object { [regex]::Match("$($_.CommandLine)", 'https://discord\.com/oauth2/authorize\S+').Value } |
            Where-Object { $_ } | Select-Object -First 1
    }
    $state = [regex]::Match($address, 'state=([\w-]+)').Groups[1].Value
    Start-Sleep 5
    Save-Picture 'browser'
    $answer = Invoke-WebRequest "http://127.0.0.1:47631/discord?error=access_denied&state=$state" -SkipHttpErrorCheck
    Write-Host "answer to the browser: $($answer.StatusCode) $(($answer.Content -replace '<[^>]+>|\s+', ' ').Trim())"
    Wait-For 'the access is offered again' { Find-Button 'Accedi con Discord' } | Out-Null
}
Remove-AppxPackage (Get-AppxPackage $name).PackageFullName
