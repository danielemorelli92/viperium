Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}

function Expect-Rejection([scriptblock]$Action) {
    $rejected = $false
    try {
        & $Action | Out-Null
    } catch {
        $rejected = $true
    }
    Assert $rejected 'The installer should have rejected the path.'
}

$installer = Join-Path $PSScriptRoot '../scripts/Install-Viperium.ps1'
$root = Join-Path ([System.IO.Path]::GetTempPath()) ('Viperium test [' + [Guid]::NewGuid().ToString('N') + ']')
$interface = Join-Path $root 'Interface'
$addons = Join-Path $interface 'AddOns'
$destination = Join-Path $addons 'Viperium'
$sibling = Join-Path $addons 'OtherAddon'
$saved = Join-Path $root 'WTF/Account/Fixture/SavedVariables'
$expected = @(
    Get-Content -LiteralPath (Join-Path $PSScriptRoot '../Viperium/Viperium.toc') |
        ForEach-Object { $_.Trim() } | Where-Object { $_ -match '\.lua$|^## (?:IconTexture|X-Viperium-Texture):' }
).Count + 1
# The client loads Bindings.xml without a TOC entry; the installer copies it too.
if (Test-Path -LiteralPath (Join-Path $PSScriptRoot '../Viperium/Bindings.xml') -PathType Leaf) {
    $expected += 1
}

try {
    [System.IO.Directory]::CreateDirectory($sibling) | Out-Null
    [System.IO.Directory]::CreateDirectory($saved) | Out-Null
    $savedData = Join-Path $saved 'Viperium.lua'
    [System.IO.File]::WriteAllText($savedData, 'Private fixture')
    Expect-Rejection { & $installer -AddOnsPath $root }

    $null = & $installer -AddOnsPath $addons -WhatIf
    Assert (-not (Test-Path -LiteralPath $destination)) 'WhatIf created an installation.'

    $null = & $installer -AddOnsPath $addons
    $files = @(Get-ChildItem -LiteralPath $destination -File)
    Assert ($files.Count -eq $expected) 'Installed files did not match the manifest.'
    Assert (Test-Path -LiteralPath (Join-Path $destination 'Emblem.tga')) 'Installed files did not include the addon icon.'
    Assert (Test-Path -LiteralPath (Join-Path $destination 'Bindings.xml')) 'Installed files did not include the key bindings.'
    Assert (Test-Path -LiteralPath (Join-Path $destination 'MinimapIcon.tga')) 'Installed files did not include the minimap artwork.'
    $database = Join-Path $addons 'ViperiumDB'
    $expectedData = @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot '../ViperiumDB') -File).Count
    Assert (@(Get-ChildItem -LiteralPath $database -File).Count -eq $expectedData) 'ViperiumDB is not complete.'
    [System.IO.File]::WriteAllText((Join-Path $database 'App.lua'), 'Written by the app')
    [System.IO.File]::WriteAllText((Join-Path $database 'old.txt'), 'Previous installation')
    [System.IO.File]::WriteAllText((Join-Path $destination 'old.txt'), 'Previous installation')
    $null = & $installer -AddOnsPath $addons
    Assert (-not (Test-Path -LiteralPath (Join-Path $destination 'old.txt'))) 'Reinstall left stale files.'
    Assert (-not (Test-Path -LiteralPath (Join-Path $database 'old.txt'))) 'Reinstall left stale data files.'
    Assert ([System.IO.File]::ReadAllText((Join-Path $database 'App.lua')) -eq 'Written by the app') 'Reinstall lost what the app wrote.'
    $leftovers = @(Get-ChildItem -LiteralPath $interface -Force -Directory |
        Where-Object { $_.Name -like 'Viperium-backup-*' -or $_.Name -like '.Viperium-*' })
    Assert ($leftovers.Count -eq 0) 'Reinstall retained a previous installation or a working directory.'
    Assert (Test-Path -LiteralPath $sibling) 'Reinstall affected a sibling addon.'
    Assert ([System.IO.File]::ReadAllText($savedData) -eq 'Private fixture') 'Reinstall changed SavedVariables.'

    # Simulate Downloads with direct ZIPs and a newer nested Actions download.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $downloads = Join-Path $root 'Downloads'
    $bundle = Join-Path $root 'bundle'
    $runtime = Join-Path $root 'Viperium'
    [IO.Directory]::CreateDirectory($downloads) | Out-Null
    [IO.Directory]::CreateDirectory($bundle) | Out-Null
    $portable = Join-Path $downloads 'Install-Viperium.ps1'
    Copy-Item -LiteralPath $installer -Destination $portable
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../Viperium') -Destination $runtime -Recurse
    $runtimeToc = Join-Path $runtime 'Viperium.toc'
    $manifest = [IO.File]::ReadAllText($runtimeToc)
    $compression = [IO.Compression.CompressionLevel]::Optimal
    [IO.File]::WriteAllText($runtimeToc, [regex]::Replace($manifest, '(?m)^## Version: .*$', '## Version: 0.1.0-alpha.9'))
    $olderZip = Join-Path $downloads 'Viperium-0.1.0-alpha.9.zip'
    [IO.Compression.ZipFile]::CreateFromDirectory($runtime, $olderZip, $compression, $true)
    [IO.File]::WriteAllText($runtimeToc, [regex]::Replace($manifest, '(?m)^## Version: .*$', '## Version: 0.1.0-alpha.10'))
    $inner = Join-Path $bundle 'Viperium-0.1.0-alpha.10.zip'
    [IO.Compression.ZipFile]::CreateFromDirectory($runtime, $inner, $compression, $true)
    [IO.Compression.ZipFile]::CreateFromDirectory($bundle, (Join-Path $downloads 'Viperium-review-configured (2).zip'))
    $null = & $portable -AddOnsPath $addons
    $installedToc = Join-Path $destination 'Viperium.toc'
    Assert (([IO.File]::ReadAllText($installedToc)).Contains('## Version: 0.1.0-alpha.10')) 'Newest archive was not chosen.'
    Assert (Test-Path -LiteralPath (Join-Path $destination 'Emblem.tga')) 'ZIP install omitted the addon icon.'
    Assert (Test-Path -LiteralPath (Join-Path $destination 'MinimapIcon.tga')) 'ZIP install omitted the minimap artwork.'
    Assert ([IO.File]::ReadAllText($savedData) -eq 'Private fixture') 'ZIP install changed SavedVariables.'

    $fixtureBin = Join-Path $root 'bin'
    [IO.Directory]::CreateDirectory($fixtureBin) | Out-Null
    $newZip = Join-Path $bundle 'Viperium-0.1.0-alpha.11.zip'
    [IO.File]::WriteAllText($runtimeToc, [regex]::Replace($manifest, '(?m)^## Version: .*$', '## Version: 0.1.0-alpha.11'))
    [IO.Compression.ZipFile]::CreateFromDirectory($runtime, $newZip, $compression, $true)
    if ($env:OS -eq 'Windows_NT') {
        [IO.File]::WriteAllText((Join-Path $fixtureBin 'gh.cmd'), @'
@echo off
if "%~2"=="list" (
  echo 12345
  exit /b 0
)
if "%~2"=="download" (
  copy /y "%VIPERIUM_INSTALL_TEST_ARCHIVE%" "%~5" >nul
  exit /b
)
exit /b 1
'@)
    } else {
        $fixtureCli = Join-Path $fixtureBin 'gh'
        [IO.File]::WriteAllText($fixtureCli, @'
#!/bin/sh
case "$2" in
  list) echo 12345 ;;
  download) cp -- "$VIPERIUM_INSTALL_TEST_ARCHIVE" "$5" ;;
  *) exit 1 ;;
esac
'@)
        & chmod +x $fixtureCli
    }
    $previousPath = $env:PATH
    $previousFixtureArchive = $env:VIPERIUM_INSTALL_TEST_ARCHIVE
    try {
        $env:PATH = $fixtureBin + [IO.Path]::PathSeparator + $previousPath
        $env:VIPERIUM_INSTALL_TEST_ARCHIVE = $newZip
        $null = & $portable -AddOnsPath $addons -FromGitHub
        Assert (([IO.File]::ReadAllText($installedToc)).Contains('## Version: 0.1.0-alpha.11')) 'GitHub update did not install the downloaded runtime.'
        $skipProbe = Join-Path $destination 'skip-probe.txt'
        [IO.File]::WriteAllText($skipProbe, 'Keep on skipped updates')
        $null = & $portable -AddOnsPath $addons -FromGitHub
        $env:VIPERIUM_INSTALL_TEST_ARCHIVE = $olderZip
        $null = & $portable -AddOnsPath $addons -FromGitHub
        Assert (Test-Path -LiteralPath $skipProbe) 'GitHub update replaced an equal or newer installation.'
        Assert (([IO.File]::ReadAllText($installedToc)).Contains('## Version: 0.1.0-alpha.11')) 'GitHub update downgraded Viperium.'
        $productionRoot = Join-Path $root 'production'
        [IO.Directory]::CreateDirectory($productionRoot) | Out-Null
        $productionZip = Join-Path $productionRoot 'Viperium-0.1.0-alpha.11.zip'
        [IO.File]::WriteAllText($runtimeToc, [IO.File]::ReadAllText($runtimeToc).Replace('X-Viperium-Mode: debug', 'X-Viperium-Mode: production'))
        [IO.Compression.ZipFile]::CreateFromDirectory($runtime, $productionZip, $compression, $true)
        $env:VIPERIUM_INSTALL_TEST_ARCHIVE = $productionZip
        $null = & $portable -AddOnsPath $addons -FromGitHub
        Assert (([IO.File]::ReadAllText($installedToc)).Contains('## X-Viperium-Mode: production')) 'GitHub update ignored an explicit mode change.'
        Assert ([IO.File]::ReadAllText($savedData) -eq 'Private fixture') 'Mode switch changed SavedVariables.'

    } finally {
        $env:PATH = $previousPath
        $env:VIPERIUM_INSTALL_TEST_ARCHIVE = $previousFixtureArchive
    }

    $invalidZip = Join-Path $downloads 'Viperium-0.1.0-alpha.11.zip'
    $invalid = [IO.Compression.ZipFile]::Open($invalidZip, [IO.Compression.ZipArchiveMode]::Create)
    try { $null = $invalid.CreateEntry('Viperium/../OtherAddon/Injected.lua') } finally { $invalid.Dispose() }
    Expect-Rejection { & $portable -AddOnsPath $addons -ZipPath $invalidZip }
    Assert (([IO.File]::ReadAllText($installedToc)).Contains('## Version: 0.1.0-alpha.11')) 'An invalid ZIP affected the current installation.'
    Assert (-not (Test-Path -LiteralPath (Join-Path $sibling 'Injected.lua'))) 'An unexpected archive path escaped extraction.'

    foreach ($version in @('1.0.0-alpha.45', '1.0.0-beta.30', '1.0.0-rc.2', '1.0.0-rc.10', '1.0.0')) {
        [IO.File]::WriteAllText($runtimeToc, [regex]::Replace($manifest, '(?m)^## Version: .*$', "## Version: $version"))
        $zipPath = Join-Path $downloads "Viperium-$version.zip"
        [IO.Compression.ZipFile]::CreateFromDirectory($runtime, $zipPath, $compression, $true)
        if ($version -in @('1.0.0-rc.10', '1.0.0')) {
            $null = & $portable -AddOnsPath $addons
            Assert ((Get-Content -LiteralPath $installedToc) -ccontains "## Version: $version") 'Prerelease selection was out of order.'
        }
    }
    try {
        $env:PATH = $fixtureBin + [IO.Path]::PathSeparator + $previousPath
        $env:VIPERIUM_INSTALL_TEST_ARCHIVE = Join-Path $downloads 'Viperium-1.0.0-rc.10.zip'
        $null = & $portable -AddOnsPath $addons -FromGitHub
        Assert (([IO.File]::ReadAllText($installedToc)) -match '(?m)^## Version: 1\.0\.0\s*$') 'The updater downgraded a stable release to an RC.'
        $null = & $portable -AddOnsPath $addons -ZipPath $env:VIPERIUM_INSTALL_TEST_ARCHIVE
        Assert (([IO.File]::ReadAllText($installedToc)).Contains('## Version: 1.0.0-rc.10')) 'Explicit local RC installation failed.'
    } finally {
        $env:PATH = $previousPath
        $env:VIPERIUM_INSTALL_TEST_ARCHIVE = $previousFixtureArchive
    }

    $toc = Join-Path $destination 'Viperium.toc'
    [System.IO.File]::WriteAllText($toc, '## Title: Unrelated addon')
    Expect-Rejection { & $installer -AddOnsPath $addons }
    Assert ([System.IO.File]::ReadAllText($toc) -eq '## Title: Unrelated addon') 'Unknown installation was overwritten.'
    $leftovers = @(Get-ChildItem -LiteralPath $interface -Force -Directory |
        Where-Object { $_.Name -like 'Viperium-backup-*' -or $_.Name -like '.Viperium-*' })
    Assert ($leftovers.Count -eq 0) 'An update left a backup or a working directory.'
    Write-Output 'Installer checks passed (WhatIf, install, cleanup, refusal, SavedVariables).'
} finally {
    if (Test-Path -LiteralPath $root) {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
