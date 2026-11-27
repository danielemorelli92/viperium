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
        ForEach-Object { $_.Trim() } | Where-Object { $_ -match '\.lua$' }
).Count + 1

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
    [System.IO.File]::WriteAllText((Join-Path $destination 'old.txt'), 'Previous installation')
    $null = & $installer -AddOnsPath $addons
    Assert (-not (Test-Path -LiteralPath (Join-Path $destination 'old.txt'))) 'Reinstall left stale files.'
    $backup = @(Get-ChildItem -LiteralPath $interface -Directory -Filter 'Viperium-backup-*')
    Assert ($backup.Count -eq 1) 'Reinstall did not create exactly one backup.'
    Assert (Test-Path -LiteralPath (Join-Path $backup[0].FullName 'old.txt')) 'Backup lost the previous files.'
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
    Assert ([IO.File]::ReadAllText($savedData) -eq 'Private fixture') 'ZIP install changed SavedVariables.'

    $invalidZip = Join-Path $downloads 'Viperium-0.1.0-alpha.11.zip'
    $invalid = [IO.Compression.ZipFile]::Open($invalidZip, [IO.Compression.ZipArchiveMode]::Create)
    try { $null = $invalid.CreateEntry('Viperium/../OtherAddon/Injected.lua') } finally { $invalid.Dispose() }
    Expect-Rejection { & $portable -AddOnsPath $addons -ZipPath $invalidZip }
    Assert (([IO.File]::ReadAllText($installedToc)).Contains('## Version: 0.1.0-alpha.10')) 'An invalid ZIP affected the current installation.'
    Assert (-not (Test-Path -LiteralPath (Join-Path $sibling 'Injected.lua'))) 'An unexpected archive path escaped extraction.'

    $toc = Join-Path $destination 'Viperium.toc'
    [System.IO.File]::WriteAllText($toc, '## Title: Unrelated addon')
    Expect-Rejection { & $installer -AddOnsPath $addons }
    Assert ([System.IO.File]::ReadAllText($toc) -eq '## Title: Unrelated addon') 'Unknown installation was overwritten.'
    Write-Output 'Installer checks passed (WhatIf, install, backup, refusal, SavedVariables).'
} finally {
    if (Test-Path -LiteralPath $root) {
        Remove-Item -LiteralPath $root -Recurse -Force
    }
}
