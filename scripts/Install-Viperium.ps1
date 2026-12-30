[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$AddOnsPath = 'C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns',
    [string]$ZipPath,
    [switch]$FromGitHub
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($FromGitHub -and $ZipPath) {
    throw 'Choose either -FromGitHub or -ZipPath.'
}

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
    if ($Name -notmatch '^Viperium-(\d{1,9})\.(\d{1,9})\.(\d{1,9})(?:-(alpha|beta|rc)\.(\d{1,9}))?(?:-configurato)?(?: \(\d+\))?\.zip$') {
        return
    }
    $stage = 3
    $sequence = 0
    if ($Matches.ContainsKey(4)) {
        $stage = @{ alpha = 0; beta = 1; rc = 2 }[$Matches[4]]
        $sequence = [int]$Matches[5]
    }
    return [pscustomobject]@{
        Core = [version]::new([int]$Matches[1], [int]$Matches[2], [int]$Matches[3], $stage)
        Sequence = $sequence
    }
}

function Compare-ArchiveVersion($Left, $Right) {
    $core = $Left.Core.CompareTo($Right.Core)
    if ($core -ne 0) {
        return $core
    }
    return $Left.Sequence.CompareTo($Right.Sequence)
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
            return [pscustomobject]@{ File = $File; Version = $null; Inner = $null }
        }
        throw "Expected exactly one Viperium runtime ZIP inside $($File.Name)."
    } finally {
        $zip.Dispose()
    }
}

function Get-GitHubBuild([string]$Work) {
    $cli = Get-Command gh -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cli) {
        throw 'Install GitHub CLI from https://cli.github.com, then run gh auth login.'
    }
    $repository = 'danielemorelli92/viperium'
    $runId = & $cli.Source run list --repo $repository --workflow package.yml --branch main --status success --limit 1 --json databaseId --jq '.[0].databaseId // empty'
    if ($LASTEXITCODE -ne 0 -or $runId -notmatch '^\d+$') {
        throw 'No successful Viperium build is accessible. Check gh auth status and repository access.'
    }
    [IO.Directory]::CreateDirectory($Work) | Out-Null
    & $cli.Source run download $runId --dir $Work --repo $repository --name Viperium-review-configured | Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw 'The configured GitHub artifact could not be downloaded. Check access and artifact retention.'
    }
    $files = @(Get-ChildItem -LiteralPath $Work -File -Filter 'Viperium-*.zip' | Where-Object { Get-ArchiveVersion $_.Name })
    if ($files.Count -ne 1) {
        throw 'The GitHub artifact should contain exactly one Viperium runtime ZIP.'
    }
    return Get-ArchiveCandidate $files[0] $false
}

function Get-ManifestVersion([string[]]$Manifest) {
    foreach ($line in $Manifest) {
        if ($line -cmatch '^## Version: (\S+)$') {
            return Get-ArchiveVersion "Viperium-$($Matches[1]).zip"
        }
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
            if ($path -cnotmatch '^Viperium/(Viperium\.toc|Bindings\.xml|[A-Za-z][A-Za-z0-9_]*\.(?:lua|tga|blp))$') {
                throw "Unexpected path in the Viperium archive: $path"
            }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $source $Matches[1]))
        }
    } finally {
        $zip.Dispose()
    }
    return $source
}

# Installs the ViperiumDB of a checkout. The packages for this script have the
# same data inside Viperium, so they do not need it.
function Install-Database([string]$Source, [string]$AddOns) {
    $marker = '## X-Viperium-Project: ViperiumDB'
    $destination = Join-Path $AddOns 'ViperiumDB'
    $manifest = @(Get-Content -LiteralPath (Join-Path $Source 'ViperiumDB.toc') -Encoding UTF8)
    $files = @('ViperiumDB.toc') + @($manifest | ForEach-Object {
        if ($_ -cmatch '^## IconTexture: Interface\\AddOns\\ViperiumDB\\([A-Za-z][A-Za-z0-9_]*\.tga)$') { $Matches[1] }
        elseif ($_ -cmatch '^[A-Za-z][A-Za-z0-9_]*\.lua$') { $_ }
    })
    $written = $null
    if (Test-Path -LiteralPath $destination) {
        Assert-RegularItem (Get-Item -LiteralPath $destination)
        $toc = Join-Path $destination 'ViperiumDB.toc'
        if (-not (Test-Path -LiteralPath $toc) -or @(Get-Content -LiteralPath $toc -Encoding UTF8) -cnotcontains $marker) {
            throw "Refusing to replace a directory without the ViperiumDB project marker: $destination"
        }
        # The desktop app writes this file.
        $app = Join-Path $destination 'App.lua'
        if (Test-Path -LiteralPath $app) { $written = [IO.File]::ReadAllBytes($app) }
    }
    $interface = Split-Path -Parent $AddOns
    $operation = [Guid]::NewGuid().ToString('N')
    $stage = Join-Path $interface ".Viperium-stage-$operation"
    $previous = Join-Path $interface ".Viperium-replace-$operation"
    try {
        [IO.Directory]::CreateDirectory($stage) | Out-Null
        foreach ($file in $files) {
            $item = Get-Item -LiteralPath (Join-Path $Source $file)
            Assert-RegularItem $item
            [IO.File]::Copy($item.FullName, (Join-Path $stage $file))
        }
        if ($written) { [IO.File]::WriteAllBytes((Join-Path $stage 'App.lua'), $written) }
        if (Test-Path -LiteralPath $destination) { [IO.Directory]::Move($destination, $previous) }
        try {
            [IO.Directory]::Move($stage, $destination)
        } catch {
            if (Test-Path -LiteralPath $previous) { [IO.Directory]::Move($previous, $destination) }
            throw
        }
        if (Test-Path -LiteralPath $previous) { [IO.Directory]::Delete($previous, $true) }
    } finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    }
}

$source = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../Viperium'))
$sourceLabel = $source
$work = $null
try {
    $archives = @(Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter 'Viperium-*.zip')
    if ($FromGitHub -or $ZipPath -or $archives.Count -gt 0 -or -not (Test-Path -LiteralPath (Join-Path $source 'Viperium.toc'))) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $work = Join-Path ([IO.Path]::GetTempPath()) ('Viperium-install-' + [Guid]::NewGuid().ToString('N'))
        if ($FromGitHub) {
            $candidate = Get-GitHubBuild $work
        } elseif ($ZipPath) {
            $file = Get-Item -LiteralPath $ZipPath
            $candidate = Get-ArchiveCandidate $file $true
        } else {
            $candidate = $archives |
                ForEach-Object { Get-ArchiveCandidate $_ $false } |
                Sort-Object -Property @{ Expression = { $_.Version.Core }; Descending = $true },
                    @{ Expression = { $_.Version.Sequence }; Descending = $true },
                    @{ Expression = { $_.File.LastWriteTimeUtc }; Descending = $true } |
                Select-Object -First 1
        }
        if (-not $candidate) {
            throw 'Put the downloaded Viperium runtime or GitHub Actions ZIP next to this script.'
        }
        $sourceLabel = $candidate.File.Name
        if ($candidate.Inner) { $sourceLabel += " ($($candidate.Inner))" }
        $source = Expand-ViperiumRuntime $candidate $work
    }
    $manifestPath = Join-Path $source 'Viperium.toc'
    $marker = '## X-Viperium-Project: Viperium'
    $manifest = @(Get-Content -LiteralPath $manifestPath -Encoding UTF8)
    if ($manifest -cnotcontains $marker) {
        throw 'The source TOC does not identify a Viperium installation.'
    }

    if ($FromGitHub) {
        $archiveVersion = Get-ManifestVersion $manifest
        if (-not $archiveVersion -or (Compare-ArchiveVersion $archiveVersion $candidate.Version) -ne 0) {
            throw 'The GitHub archive version does not match its TOC.'
        }
    }

    $files = @('Viperium.toc')
    foreach ($line in $manifest) {
        $entry = $line.Trim()
        if ($entry.StartsWith('## IconTexture:') -or $entry.StartsWith('## X-Viperium-Texture:')) {
            if ($entry -cnotmatch '^## (?:IconTexture|X-Viperium-Texture):\s*Interface\\AddOns\\Viperium\\([A-Za-z][A-Za-z0-9_]*\.(?:tga|blp))$') {
                throw "Invalid Viperium manifest texture: $entry"
            }
            $entry = $Matches[1]
        } elseif ($entry.Length -eq 0 -or $entry.StartsWith('#')) {
            continue
        } elseif ($entry -cnotmatch '^[A-Za-z][A-Za-z0-9_]*\.lua$') {
            throw "Invalid Viperium manifest entry: $entry"
        }
        if ($files -contains $entry) {
            throw "Duplicate Viperium manifest entry: $entry"
        }
        $files += $entry
    }
    if ($files.Count -lt 3) {
        throw 'The Viperium runtime is incomplete.'
    }
    # The client loads Bindings.xml from the addon folder without a TOC entry.
    if (Test-Path -LiteralPath (Join-Path $source 'Bindings.xml') -PathType Leaf) {
        $files += 'Bindings.xml'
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
        $installedManifest = @(Get-Content -LiteralPath $existingToc.FullName -Encoding UTF8)
        if ($installedManifest -cnotcontains $marker) {
            throw "Refusing to replace a directory without the Viperium project marker: $destination"
        }
        if ($FromGitHub) {
            $installedVersion = Get-ManifestVersion $installedManifest
            $sameMode = ($installedManifest -ccontains '## X-Viperium-Mode: debug') -eq
                ($manifest -ccontains '## X-Viperium-Mode: debug')
            $comparison = if ($installedVersion) { Compare-ArchiveVersion $installedVersion $candidate.Version } else { -1 }
            if ($comparison -gt 0 -or ($comparison -eq 0 -and $sameMode)) {
                Write-Output "Viperium is up to date ($sourceLabel)."
                return
            }
        }
    }
    if (-not $PSCmdlet.ShouldProcess($destination, "Install Viperium from $sourceLabel")) {
        return
    }

    if (-not $work) {
        Install-Database (Join-Path (Split-Path -Parent $source) 'ViperiumDB') $addonDirectory.FullName
    }

    $interface = $addonDirectory.Parent.FullName
    $operation = [Guid]::NewGuid().ToString('N')
    $stage = Join-Path $interface ".Viperium-stage-$operation"
    $previous = Join-Path $interface ".Viperium-replace-$operation"
    $movedPrevious = $false

    try {
        [System.IO.Directory]::CreateDirectory($stage) | Out-Null
        foreach ($file in $files) {
            [System.IO.File]::Copy((Join-Path $source $file), (Join-Path $stage $file))
        }
        if ($hasPrevious) {
            [System.IO.Directory]::Move($destination, $previous)
            $movedPrevious = $true
        }
        try {
            [System.IO.Directory]::Move($stage, $destination)
        } catch {
            if ($movedPrevious -and -not (Test-Path -LiteralPath $destination)) {
                [System.IO.Directory]::Move($previous, $destination)
            }
            throw
        }
    } finally {
        if (Test-Path -LiteralPath $stage) {
            Remove-Item -LiteralPath $stage -Recurse -Force
        }
    }

    if ($movedPrevious) {
        [System.IO.Directory]::Delete($previous, $true)
    }
    Write-Output "Installed $sourceLabel in $destination"
} finally {
    if ($work -and (Test-Path -LiteralPath $work)) {
        Remove-Item -LiteralPath $work -Recurse -Force
    }
}
