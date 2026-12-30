# Builds, signs and publishes one release: the addon package, the installer of
# the desktop app and the file its updater reads. Run by package.yml only.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location (Join-Path $PSScriptRoot '..')

foreach ($name in 'VIPERIUM_GUILD_HASH', 'TAURI_SIGNING_PRIVATE_KEY', 'VIPERIUM_UPDATE_PUBKEY', 'VIPERIUM_DISCORD_SERVER', 'VIPERIUM_NOTES') {
    if (-not [Environment]::GetEnvironmentVariable($name)) { throw "Missing $name (see RELEASE.md)" }
}
if ($env:VIPERIUM_DISCORD_SERVER -notmatch '^\d{17,20}$') { throw 'VIPERIUM_DISCORD_SERVER is not a server ID of 17-20 digits' }
# Only the status is printed: the reply names the server and its members.
$widget = "https://discord.com/api/v10/guilds/$env:VIPERIUM_DISCORD_SERVER/widget.json"
$status = (Invoke-WebRequest $widget -UserAgent 'DiscordBot (https://github.com, 1)' -SkipHttpErrorCheck).StatusCode
if ($status -ne 200) { throw "The Discord widget answers $status (403: widget off, 404: wrong server ID)" }
Write-Output 'The Discord widget answers'
if ($env:VIPERIUM_MODE -ne 'production') { throw 'Only a production build can be published' }

$output = Join-Path $PWD 'dist'
$arguments = @('--mode', 'production', '--output', $output)
if ($env:VIPERIUM_VERSION) { $arguments += '--version', $env:VIPERIUM_VERSION }
if ($env:VIPERIUM_MINIMUM_VERSION) { $arguments += '--minimum-version', $env:VIPERIUM_MINIMUM_VERSION }
python scripts/package.py @arguments
$split = Get-ChildItem $output -Filter 'Viperium-*-split.zip' | Select-Object -First 1
$package = Get-Item ($split.FullName -replace '-split\.zip$', '.zip')
$version = $package.BaseName -replace '^Viperium-', ''
$tag = "v$version"

npx --yes $env:TAURI_CLI signer sign $package.FullName | Out-Null
npx --yes $env:TAURI_CLI signer sign $split.FullName | Out-Null

Push-Location desktop/app
$settings = Join-Path $output 'updater.json'
@{ bundle = @{ createUpdaterArtifacts = $true }; plugins = @{ updater = @{ pubkey = $env:VIPERIUM_UPDATE_PUBKEY } } } |
    ConvertTo-Json -Depth 5 | Set-Content $settings -Encoding utf8NoBOM
npx --yes $env:TAURI_CLI build --ci --config $settings -- --locked
Pop-Location
$setup = Get-ChildItem desktop/target/release/bundle/nsis -Filter '*-setup.exe' | Select-Object -First 1
# A constant name gives the members one link that never changes.
$installer = Join-Path $output 'Viperium-Installer.exe'
Copy-Item $setup.FullName $installer
Copy-Item "$($setup.FullName).sig" "$installer.sig"

# A public key that does not match the secret would stop every installed app.
cargo run --quiet --locked --manifest-path desktop/Cargo.toml -p viperium-desktop-core --example verify -- $package.FullName $split.FullName $installer

$notes = ($env:VIPERIUM_NOTES -split '\s+/\s+' | ForEach-Object { "- $_" }) -join "`n"
$app = (Get-Content desktop/app/tauri.conf.json -Raw | ConvertFrom-Json).version
if (-not $app) { $app = [regex]::Match((Get-Content desktop/Cargo.toml -Raw), '(?m)^version = "([^"]+)"').Groups[1].Value }
@{
    version = $app
    notes = $notes
    pub_date = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    platforms = @{
        'windows-x86_64' = @{
            signature = (Get-Content "$($setup.FullName).sig" -Raw).Trim()
            url = "https://github.com/$env:GITHUB_REPOSITORY/releases/download/$tag/Viperium-Installer.exe"
        }
    }
} | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $output 'latest.json') -Encoding utf8NoBOM

$text = Join-Path $output 'notes.md'
Set-Content $text $notes -Encoding utf8NoBOM
if ($env:VIPERIUM_CHANNEL -eq 'check') {
    Write-Host "Viperium $version is built and signed; nothing was published"
    exit 0
}
$options = @('--title', "Viperium $version", '--notes-file', $text, '--target', $env:GITHUB_SHA)
if ($env:VIPERIUM_CHANNEL -eq 'trial') { $options += '--prerelease' }
gh release create $tag $package.FullName "$($package.FullName).sig" $split.FullName "$($split.FullName).sig" $installer (Join-Path $output 'latest.json') --repo $env:GITHUB_REPOSITORY @options
