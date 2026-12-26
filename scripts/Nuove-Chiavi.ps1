# Crea, una volta sola, la coppia di chiavi che firma gli aggiornamenti di
# Viperium. La chiave privata resta su questo PC e nei segreti di GitHub.
#   powershell -ExecutionPolicy Bypass -File scripts\Nuove-Chiavi.ps1
$ErrorActionPreference = 'Stop'
$repository = 'https://github.com/danielemorelli92/viperium'
$tool = 'https://github.com/tauri-apps/tauri/releases/download/tauri-cli-v2.13.1/cargo-tauri-x86_64-pc-windows-msvc.zip'
$digest = 'B4ECDDD30C3150E0C9CA829A2B65D8C56E03ADFB94BB9BB2437CAFB2C0B32F3C'

$folder = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Viperium-chiavi'
$key = Join-Path $folder 'viperium.key'
if (Test-Path $key) {
    Write-Host "Le chiavi esistono già in $folder. Le riuso: cambiarle bloccherebbe gli aggiornamenti."
} else {
    $work = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid())
    New-Item -ItemType Directory $work, $folder -Force | Out-Null
    try {
        $archive = Join-Path $work 'tool.zip'
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest $tool -OutFile $archive -UseBasicParsing
        if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $digest) { throw 'Il programma scaricato non è quello atteso: non lo uso.' }
        Expand-Archive $archive $work
        # With --ci and no password option, the key has no password.
        & (Join-Path $work 'cargo-tauri.exe') signer generate --ci -w $key | Out-Null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $key)) { throw 'Le chiavi non sono state create.' }
    } finally {
        Remove-Item $work -Recurse -Force
    }
}

Get-Content $key -Raw | ForEach-Object { $_.Trim() } | Set-Clipboard
Start-Process "$repository/settings/secrets/actions/new"
Write-Host ''
Write-Host '1. Nella pagina che si apre scrivi il nome  TAURI_SIGNING_PRIVATE_KEY'
Write-Host '   e incolla il valore con Ctrl+V. Poi premi "Add secret".'
Read-Host '   Fatto? Premi Invio'
Get-Content "$key.pub" -Raw | ForEach-Object { $_.Trim() } | Set-Clipboard
Start-Process "$repository/settings/variables/actions/new"
Write-Host '2. Nella seconda pagina scrivi il nome  VIPERIUM_UPDATE_PUBKEY'
Write-Host '   e incolla il valore con Ctrl+V. Poi premi "Add variable".'
Read-Host '   Fatto? Premi Invio'
Set-Clipboard ' '
Write-Host "Finito. Fai una copia della cartella $folder in un posto sicuro:"
Write-Host 'senza quella chiave le app già installate non accettano più aggiornamenti. Non inviarla a nessuno.'
