# Packs the built app for the Microsoft Store, which signs it by itself.
param([Parameter(Mandatory)][string]$Program, [Parameter(Mandatory)][string]$Output)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$desktop = Join-Path $PSScriptRoot '../desktop'
$tools = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64" | Where-Object { Test-Path "$_\makeappx.exe" } |
    Sort-Object { [version]$_.Parent.Name } | Select-Object -Last 1
if (-not $tools) { throw 'The Windows SDK is missing' }

# The program has a name of its own: the uninstaller of the app from GitHub
# closes every viperium-desktop.exe.
$layout = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) "store-$([guid]::NewGuid())")
Copy-Item $Program "$layout\Viperium.exe"
Copy-Item "$desktop\store\images" $layout -Recurse

# The Store wants a first number above zero and keeps the fourth for itself.
$app = [version][regex]::Match((Get-Content "$desktop\Cargo.toml" -Raw), '(?m)^version = "([^"]+)"').Groups[1].Value
$version = "$($app.Major + 1).$($app.Minor).$($app.Build).0"
[xml]$manifest = Get-Content "$desktop\store\AppxManifest.xml" -Raw
$manifest.Package.Identity.Version = $version
$manifest.Save("$layout\AppxManifest.xml")

$settings = "$layout-pri.xml"
& "$tools\makepri.exe" createconfig /cf $settings /dq it-IT /pv 10.0.0 /o | Out-Null
& "$tools\makepri.exe" new /pr $layout /cf $settings /mn "$layout\AppxManifest.xml" /of "$layout\resources.pri" /o | Out-Null
New-Item -ItemType Directory -Force (Split-Path $Output) | Out-Null
& "$tools\makeappx.exe" pack /d $layout /p $Output /o | Out-Null
Write-Output "Viperium $version for the Store: $Output"
