# The app that the Store gives today, used as a member uses it: installation,
# calendar, guides, no network, trials and back, an update with the game open
# and the data for the addon. Nothing here is the game: a program with its name
# stands for it. Only for a throwaway Windows machine.
param([string]$Pictures)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
. $PSScriptRoot/window.ps1

$game = 'C:\World of Warcraft\_forever_'
$addons = "$game\Interface\AddOns"
$data = "$addons\ViperiumDB\App.lua"
$hosts = "$env:SystemRoot\System32\drivers\etc\hosts"
$title = 'Serata di prova'

function Get-Addon([string]$Folder = 'Viperium') {
    $toc = "$addons\$Folder\$Folder.toc"
    if (Test-Path $toc) { [regex]::Match((Get-Content $toc -Raw), '(?m)^## Version: ([\d.]+)').Groups[1].Value }
}
function Wait-Addon([string]$Version, [string]$Kind) {
    Wait-For "the $Kind addon $Version, in two folders" { (Get-Addon) -eq $Version -and (Get-Addon ViperiumDB) -eq $Version } 180 | Out-Null
}
function Switch-Trials([string]$Wanted) {
    $switch = Wait-For 'the switch of the trials' { Find-Switch 'Versioni di prova' }
    if ($switch.Current.ToggleState -eq $Wanted) { throw "The trials were already $Wanted" }
    $switch.Toggle()
}
function Open-Guides([string]$Chapter) {
    Invoke-Button 'Dungeon e Raid'
    Invoke-Button "Onyxia's Lair"
    Wait-For "the guide of a raid: $Chapter" { Find-Text $Chapter } | Out-Null
    Save-Picture "raid-$(Get-Addon)"
    Invoke-Button 'Classi'
    Invoke-Button 'Warrior'
    # The list of the classes has "missioni" on its buttons too.
    Wait-For 'the guide of a class' { Find-Text 'Per salire' } | Out-Null
    Invoke-Button 'Missioni'
    Wait-For 'the quests of a class' { Find-Button 'Berserker Stance' } | Out-Null
    Save-Picture "class-$(Get-Addon)"
    Invoke-Button 'Panoramica'
}

$releases = Invoke-RestMethod 'https://api.github.com/repos/danielemorelli92/viperium/releases?per_page=100' | ForEach-Object { $_ } |
    Where-Object { $_.name -notlike 'SOSPESA*' }
$stable, $newest = ($releases | Where-Object { -not $_.prerelease }), $releases |
    ForEach-Object { $_ | ForEach-Object { [version]$_.tag_name.TrimStart('v') } | Sort-Object | Select-Object -Last 1 }

New-Item -ItemType Directory -Force $game | Out-Null
winget install 9NP2CBH1TT96 --source msstore --accept-source-agreements --accept-package-agreements --disable-interactivity | Select-Object -Last 1
Write-Host "installed $((Get-AppxPackage $name).PackageFullName)"
Start-Store
Invoke-Button 'Installa'
Wait-Addon $stable 'stable'

# What the addon saves for the app.
$saved = "$game\WTF\Account\PROVA\SavedVariables"
New-Item -ItemType Directory -Force $saved | Out-Null
$start = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 90000
Set-Content "$saved\Viperium.lua" @"
ViperiumExport = { ["format"] = 1, ["at"] = 5, ["events"] = {
{ ["key"] = "Player-1-0000000A:00000000000000ab", ["title"] = "$title", ["kind"] = "raid", ["start"] = $start, ["duration"] = 60, ["cutoff"] = $start, ["mine"] = "C" },
} }
"@
Wait-For 'the event saved by the addon' { Find-Text $title } | Out-Null
Open-Guides 'Dal portale alla tana'

Switch-Trials 'On'
Wait-Addon $newest 'newest'
# The page reads the guides that came with the addon, not its own.
$guides = "$addons\ViperiumDB\AppGuides.lua"
$text = [IO.File]::ReadAllText($guides)
if (-not $text.Contains('Dal portale alla tana')) { throw 'The package has other guides' }
[IO.File]::WriteAllText($guides, $text.Replace('Dal portale alla tana', 'Dal portale alla prova'))

Switch-Trials 'Off'
Start-Sleep 30
if ((Get-Addon) -ne $newest) { throw 'Without the trials the addon went back' }
Wait-For 'without the trials the version stays until a newer stable one' { Find-Text 'Addon aggiornato' } | Out-Null

# No network, also at the start of the app.
$before = [IO.File]::ReadAllText($hosts)
Add-Content $hosts "`n127.0.0.1 api.github.com`n127.0.0.1 github.com`n127.0.0.1 discord.com"
Clear-DnsClientCache
Invoke-Button 'Controlla ora'
Wait-For 'the page tells that the network is missing' { Find-Text 'Rete non raggiungibile' } | Out-Null
Get-Store | Stop-Process
Start-Sleep 2
Start-Store
Wait-For 'the home page opens without network' { Find-Text $title } | Out-Null
Wait-For 'the state of the addon tells it too' { Find-Text 'Rete non raggiungibile' } | Out-Null
Save-Picture 'offline'
if ((Get-Addon) -ne $newest) { throw 'Without network the addon changed' }
Open-Guides 'Dal portale alla prova'
[IO.File]::WriteAllText($hosts, $before)
Clear-DnsClientCache
Invoke-Button 'Controlla ora'
Wait-For 'the network is back' { Find-Text 'Addon aggiornato' } | Out-Null

# The way back to the stable version: out and in again, with the trials off.
Invoke-Button 'Opzioni'
Invoke-Button 'Disinstalla…'
Start-Sleep 1
Invoke-Button 'Disinstalla'
Wait-For 'the addon is removed' { -not (Test-Path "$addons\Viperium") -and -not (Test-Path "$addons\ViperiumDB") } | Out-Null
if (-not (Test-Path "$saved\Viperium.lua")) { throw 'The saved data went away without a request' }
Invoke-Button 'Installa'
Wait-Addon $stable 'stable'

# From here the page has the names of real people: nothing of it is printed.
$Private = $true
Invoke-Button 'Opzioni'
(Wait-For 'the switch of Discord' { Find-Switch 'Chi è su Discord' }).Toggle()
Wait-For 'the data for the addon' { (Get-Content $data -Raw) -like '*discord = {*' } 60 | Out-Null
Copy-Item "$env:SystemRoot\System32\PING.EXE" "$game\WowForever.exe"
$playing = Start-Process "$game\WowForever.exe" '-t', '127.0.0.1' -PassThru -WindowStyle Hidden
Wait-For 'the app sees the game' { Find-Text 'Gioco aperto' } 60 | Out-Null
Switch-Trials 'On'
Wait-Addon $newest 'newest'
Invoke-Button 'Panoramica'
Wait-For 'it asks to open the game again' { Find-Text 'Chiudi e riapri il gioco per usarla' } | Out-Null
if ((Get-Content $data -Raw) -notlike '*discord = {*') { throw 'The update lost the data for the addon' }
Stop-Process $playing
Wait-For 'the game is closed and nothing more is asked' { (Find-Text 'Gioco chiuso') -and -not (Find-Text 'Chiudi e riapri il gioco per usarla') } 60 | Out-Null
Wait-For 'nothing is left of the version before' { -not (Get-ChildItem $addons -Recurse -Filter 'Precedenti.txt') -and @(Get-ChildItem $addons).Count -eq 2 } | Out-Null

# The installed addon reads what the app wrote, with the Lua of the game.
pip install --quiet lupa==2.9
python "$PSScriptRoot/read_data.py" $addons
