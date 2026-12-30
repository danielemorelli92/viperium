# An old copy of the app, built from this source, finds in the Microsoft Store
# the version published today and moves to it: with a click, then alone with the
# window closed. Only for a throwaway Windows machine.
param([Parameter(Mandatory)][string]$Package, [string]$Pictures)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
. $PSScriptRoot/window.ps1

$game = 'C:\World of Warcraft\_forever_'
$addon = "$game\Interface\AddOns\Viperium"
New-Item -ItemType Directory -Force $addon | Out-Null
# Newer than any other: GitHub often refuses the many requests of its own machines.
Set-Content "$addon\Viperium.toc" '## Version: 9999.0.0'
$signed = Protect-Package $Package
function Get-Installed { (Get-AppxPackage $name).Version }

# The Store updates only what this machine got from it once.
winget install 9NP2CBH1TT96 --source msstore --accept-source-agreements --accept-package-agreements --disable-interactivity | Select-Object -Last 1
$published = Get-Installed
Write-Host "in the Store: $published"

foreach ($way in 'click', 'alone', 'asked') {
    if ($way -eq 'asked') {
        # Who paused the updates in the Store.
        $policy = 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore'
        New-Item -Force $policy | Out-Null
        Set-ItemProperty $policy AutoDownload 2 -Type DWord
    }
    Remove-AppxPackage (Get-AppxPackage $name).PackageFullName
    Add-AppxPackage $signed
    $old = Get-Installed
    Write-Host "== $way, from $old"
    # As after the first installation. Windows keeps the files of a package apart.
    $data = "$env:LOCALAPPDATA\Packages\$((Get-AppxPackage $name).PackageFamilyName)\LocalCache\Local\io.github.danielemorelli92.viperium.store"
    New-Item -ItemType Directory -Force $data | Out-Null
    @{ folder = $game; started = $true } | ConvertTo-Json | Set-Content "$data\impostazioni.json" -Encoding utf8NoBOM
    Start-Store
    Wait-For 'the home page opens' { Find-Text 'Prossimo evento' } | Out-Null
    $begin = Get-Date
    if ($way -ne 'alone') {
        Wait-For 'the new version is offered' { Find-Button 'Aggiorna ora' } 120 | Out-Null
        Save-Picture 'offered'
        Get-Names | Where-Object { $_ -like '*nuova app*' } | ForEach-Object { Write-Host "shown: $_" }
        Invoke-Button 'Aggiorna ora'
        Start-Sleep 2
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | ForEach-Object { Write-Host "started: $($_.CommandLine)" }
    } else {
        (Get-Window).CloseMainWindow() | Out-Null
    }
    foreach ($turn in 1..70) {
        Start-Sleep 3
        if ($turn % 5 -eq 0) { Save-Picture "$way-$turn"; Write-Host "$($turn * 3) s: $(Get-Installed), processes $(@(Get-Store).Count)" }
        if ((Get-Installed) -ne $old) { break }
        if ($way -eq 'asked' -and -not $answered) {
            if ($turn -eq 2) { Save-Picture 'question' }
            # The question of the Store is in a window of its own or over ours.
            $all = [Windows.Automation.AutomationElement]::RootElement.FindAll('Descendants', [Windows.Automation.PropertyCondition]::new(
                [Windows.Automation.AutomationElement]::ControlTypeProperty, [Windows.Automation.ControlType]::Button))
            if ($turn -eq 2) { Write-Host "buttons: $(($all | ForEach-Object { $_.Current.Name }) -join ' | ')" }
            $yes = $all | Where-Object { $_.Current.Name -in 'Install', 'Update', 'Yes', 'OK', 'Installa', 'Aggiorna' } | Select-Object -First 1
            if ($yes) {
                Write-Host "answered: $($yes.Current.Name)"
                $yes.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
                $answered = $true
            }
        }
    }
    Write-Host "now $(Get-Installed) after $([int]((Get-Date) - $begin).TotalSeconds) s"
    if ((Get-Installed) -ne $published) {
        Get-Names | ForEach-Object { Write-Host "shown: $_" }
        throw 'The app did not update'
    }
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | ForEach-Object { Write-Host "waiting: $($_.CommandLine)" }
    Wait-For 'the new version opens again' { Get-Store } 90 | Out-Null
    Start-Sleep 5
    Write-Host "window open: $([bool](Get-Window)), path: $((Get-Store).Path)"
    Save-Picture "$way-after"
    if ([bool](Get-Window) -ne ($way -ne 'alone')) { throw 'The window is not as expected after the update' }
}
