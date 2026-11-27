[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$AddOnsPath = 'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns',
    [string]$ZipPath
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
function Get-ArchiveVersion([string]$Name) {
    if ($Name -match '^Viperium-(\d+)\.(\d+)\.(\d+)-alpha\.(\d+)(?:-configurato)?(?: \(\d+\))?\.zip$') {
        return [version]::new([int]$Matches[1], [int]$Matches[2], [int]$Matches[3], [int]$Matches[4])
    }
}

function Get-ArchiveCandidate([System.IO.FileInfo]$File, [bool]$Explicit) {
    Assert-RegularItem $File
    $version = Get-ArchiveVersion $File.Name
    if ($version) {
        return [pscustomobject]@{ File = $File; Version = $version; Inner = $null }
    }
    if (-not $Explicit -and $File.Name -notmatch '^Viperium-review(?:-[\w-]+)?(?: \(\d+\))?\.zip$') {
        return
    }
    $zip = [IO.Compression.ZipFile]::OpenRead($File.FullName)
    try {
        $inner = @($zip.Entries | Where-Object { Get-ArchiveVersion $_.FullName })
        if ($inner.Count -eq 1) {
            return [pscustomobject]@{
                File = $File; Version = (Get-ArchiveVersion $inner[0].FullName); Inner = $inner[0].FullName
            }
        }
        if ($Explicit -and $inner.Count -eq 0) {
            return [pscustomobject]@{ File = $File; Version = [version]'0.0'; Inner = $null }
        }
        throw "Expected exactly one Viperium alpha ZIP inside $($File.Name)."
    } finally {
        $zip.Dispose()
    }
}

function Expand-ViperiumRuntime($Candidate, [string]$Work) {
    $archive = $Candidate.File.FullName
    if ($Candidate.Inner) {
        [IO.Directory]::CreateDirectory($Work) | Out-Null
        $archive = Join-Path $Work 'runtime.zip'
        $zip = [IO.Compression.ZipFile]::OpenRead($Candidate.File.FullName)
        try {
            [IO.Compression.ZipFileExtensions]::ExtractToFile($zip.GetEntry($Candidate.Inner), $archive)
        } finally {
            $zip.Dispose()
        }
    }

    $source = Join-Path $Work 'Viperium'
    [IO.Directory]::CreateDirectory($source) | Out-Null
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        foreach ($entry in $zip.Entries) {
            $path = $entry.FullName.Replace('\', '/')
            if ($path -ceq 'Viperium/') { continue }
            if ($path -cnotmatch '^Viperium/(Viperium\.toc|[A-Za-z][A-Za-z0-9_]*\.lua)$') {
                throw "Unexpected path in the Viperium archive: $path"
            }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $source $Matches[1]))
        }
    } finally {
        $zip.Dispose()
    }
    return $source
}

$source = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../Viperium'))
$sourceLabel = $source
$work = $null
try {
    $archives = @(Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter 'Viperium-*.zip')
    if ($ZipPath -or $archives.Count -gt 0 -or -not (Test-Path -LiteralPath (Join-Path $source 'Viperium.toc'))) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        if ($ZipPath) {
            $file = Get-Item -LiteralPath $ZipPath
            $candidate = Get-ArchiveCandidate $file $true
        } else {
            $candidate = $archives |
                ForEach-Object { Get-ArchiveCandidate $_ $false } |
                Sort-Object -Property @{ Expression = { $_.Version }; Descending = $true },
                    @{ Expression = { $_.File.LastWriteTimeUtc }; Descending = $true } |
                Select-Object -First 1
        }
        if (-not $candidate) {
            throw 'Put the downloaded Viperium alpha or GitHub Actions ZIP next to this script.'
        }
        $sourceLabel = $candidate.File.Name
        if ($candidate.Inner) { $sourceLabel += " ($($candidate.Inner))" }
        $work = Join-Path ([IO.Path]::GetTempPath()) ('Viperium-install-' + [Guid]::NewGuid().ToString('N'))
        $source = Expand-ViperiumRuntime $candidate $work
    }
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
    if (-not $PSCmdlet.ShouldProcess($destination, "Install Viperium from $sourceLabel")) {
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

    Write-Output "Installed $sourceLabel in $destination"
    if ($movedPrevious) {
        Write-Output "Previous installation: $backup"
    }
} finally {
    if ($work -and (Test-Path -LiteralPath $work)) {
        Remove-Item -LiteralPath $work -Recurse -Force
    }
}
