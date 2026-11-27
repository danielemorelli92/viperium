[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$PreviousZip
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$archives = @(Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter 'Viperium-0.1.0-alpha.*.zip' | Where-Object { $_.BaseName -notlike '*-configurato' })
if ($archives.Count -ne 1) {
    throw 'Extract the GitHub Actions artifact and keep this script next to its single Viperium ZIP.'
}
$output = Join-Path $PSScriptRoot ($archives[0].BaseName + '-configurato.zip')
if (Test-Path -LiteralPath $output) {
    throw 'Move the existing configured ZIP before running this script again.'
}
$work = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
try {
    $previous = Join-Path $work 'previous'
    $current = Join-Path $work 'current'
    Expand-Archive -LiteralPath $PreviousZip -DestinationPath $previous
    Expand-Archive -LiteralPath $archives[0].FullName -DestinationPath $current
    $oldBase = [IO.File]::ReadAllText((Join-Path $previous 'Viperium/Base.lua'))
    $line = [regex]::Match($oldBase, '(?m)^addon\.configuredGuildHash = "[0-9a-f]{64}"\r?$')
    if (-not $line.Success) {
        throw 'Choose the previously configured Viperium ZIP.'
    }
    $basePath = Join-Path $current 'Viperium/Base.lua'
    $base = [IO.File]::ReadAllText($basePath)
    $marker = 'addon.configuredGuildHash = nil'
    if (-not $base.Contains($marker)) {
        throw 'This archive is already configured.'
    }
    [IO.File]::WriteAllText($basePath, $base.Replace($marker, $line.Value.TrimEnd()))
    Compress-Archive -LiteralPath (Join-Path $current 'Viperium') -DestinationPath $output
    Write-Output $output
} finally {
    if (Test-Path -LiteralPath $work) {
        Remove-Item -LiteralPath $work -Recurse -Force
    }
}
