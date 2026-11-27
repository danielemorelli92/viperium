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
