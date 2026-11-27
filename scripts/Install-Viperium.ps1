[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$AddOnsPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$addonDirectory = Get-Item -LiteralPath $AddOnsPath
if ($addonDirectory -isnot [System.IO.DirectoryInfo] -or
    $addonDirectory.Name -ine 'AddOns' -or
    $null -eq $addonDirectory.Parent -or
    $addonDirectory.Parent.Name -ine 'Interface') {
    throw 'Select the existing Interface/AddOns directory of the Forever client.'
}

function Assert-RegularItem([System.IO.FileSystemInfo]$Item) {
    if (($Item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Symbolic links and junctions are not supported here: $($Item.FullName)"
    }
}

Assert-RegularItem $addonDirectory
Assert-RegularItem $addonDirectory.Parent
$source = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../Viperium'))
$manifestPath = Join-Path $source 'Viperium.toc'
$marker = '## X-Viperium-Project: Viperium'
$manifest = @(Get-Content -LiteralPath $manifestPath -Encoding UTF8)
if ($manifest -cnotcontains $marker) {
    throw 'The source TOC does not identify a Viperium installation.'
}

$files = @('Viperium.toc')
foreach ($line in $manifest) {
    $entry = $line.Trim()
    if ($entry.Length -eq 0 -or $entry.StartsWith('#')) {
        continue
    }
    if ($entry -cnotmatch '^[A-Za-z][A-Za-z0-9_]*\.lua$' -or $files -contains $entry) {
        throw "Invalid or duplicate Viperium manifest entry: $entry"
    }
    $files += $entry
}
if ($files.Count -lt 3) {
    throw 'The Viperium runtime is incomplete.'
}
Assert-RegularItem (Get-Item -LiteralPath $source)
foreach ($file in $files) {
    $item = Get-Item -LiteralPath (Join-Path $source $file)
    if ($item -isnot [System.IO.FileInfo]) {
        throw "Expected a runtime file: $file"
    }
    Assert-RegularItem $item
}

$destination = Join-Path $addonDirectory.FullName 'Viperium'
if ([System.IO.Path]::GetFullPath($destination).Equals($source, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Run the installer from a checkout outside the game directory.'
}
$hasPrevious = Test-Path -LiteralPath $destination
if ($hasPrevious) {
    $existing = Get-Item -LiteralPath $destination
    if ($existing -isnot [System.IO.DirectoryInfo]) {
        throw "The destination is not an addon directory: $destination"
    }
    Assert-RegularItem $existing
    $existingToc = Get-Item -LiteralPath (Join-Path $destination 'Viperium.toc')
    Assert-RegularItem $existingToc
    if (@(Get-Content -LiteralPath $existingToc.FullName -Encoding UTF8) -cnotcontains $marker) {
        throw "Refusing to replace a directory without the Viperium project marker: $destination"
    }
}
if (-not $PSCmdlet.ShouldProcess($destination, 'Install the Viperium runtime')) {
    return
}

$interface = $addonDirectory.Parent.FullName
$operation = [Guid]::NewGuid().ToString('N')
$stage = Join-Path $interface ".Viperium-stage-$operation"
$backup = Join-Path $interface "Viperium-backup-$operation"
$movedPrevious = $false

try {
    [System.IO.Directory]::CreateDirectory($stage) | Out-Null
    foreach ($file in $files) {
        [System.IO.File]::Copy((Join-Path $source $file), (Join-Path $stage $file))
    }
    if ($hasPrevious) {
        [System.IO.Directory]::Move($destination, $backup)
        $movedPrevious = $true
    }
    try {
        [System.IO.Directory]::Move($stage, $destination)
    } catch {
        if ($movedPrevious -and -not (Test-Path -LiteralPath $destination)) {
            [System.IO.Directory]::Move($backup, $destination)
        }
        throw
    }
} finally {
    if (Test-Path -LiteralPath $stage) {
        Remove-Item -LiteralPath $stage -Recurse -Force
    }
}

Write-Output "Installed Viperium in $destination"
if ($movedPrevious) {
    Write-Output "Previous installation: $backup"
}
