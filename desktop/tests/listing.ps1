# Shows what the Microsoft Store tells about the published app, and whether
# Discord knows the app as the access needs it. Reads only public addresses.
param([string]$Id = '9NP2CBH1TT96', [string]$Market = 'IT', [string]$Language = 'it-IT', [string]$Pictures)
$ErrorActionPreference = 'Stop'

$page = Invoke-RestMethod "https://storeedgefd.dsp.mp.microsoft.com/v9.0/products/${Id}?market=$Market&locale=$Language&deviceFamily=Windows.Desktop"
$listing = $page.Payload
$listing | Select-Object * -ExcludeProperty Skus, Images, Screenshots | ConvertTo-Json -Depth 6 | Write-Output
$images = @($listing.Images) + @($listing.Screenshots) | Where-Object Url
$images | ForEach-Object { Write-Output "picture: $($_.ImageType) $($_.Width)x$($_.Height) $($_.Caption) $($_.Url)" }
if ($Pictures) {
    New-Item -ItemType Directory -Force $Pictures | Out-Null
    $images | ForEach-Object { $i = 0 } { Invoke-WebRequest $_.Url -OutFile "$Pictures/listing-$(($i++)).png" }
}

$catalog = Invoke-RestMethod "https://displaycatalog.mp.microsoft.com/v7.0/products/${Id}?market=$Market&languages=$Language&MS-CV=viperium.1"
$catalog.Product.DisplaySkuAvailabilities.Sku.Properties.Packages |
    ForEach-Object { Write-Output "package: $($_.PackageFullName) $($_.Architectures -join ',') $($_.Languages -join ',') $($_.MaxDownloadSizeInBytes)" }

$privacy = $listing.PrivacyUrl
if ($privacy) { Write-Output "privacy: $((Invoke-WebRequest $privacy -SkipHttpErrorCheck).StatusCode) $privacy" }

# A code that Discord never gave. An application without "Public Client" gets
# invalid_client instead of a word on the code or on the address.
$client = [regex]::Match((Get-Content "$PSScriptRoot/../core/src/account.rs" -Raw), 'else \{ "(\d+)" \}').Groups[1].Value
foreach ($redirect in 'http://127.0.0.1:47631/discord', 'http://127.0.0.1:47632/discord', 'http://127.0.0.1:1/other') {
    $reply = Invoke-WebRequest 'https://discord.com/api/v10/oauth2/token' -Method Post -SkipHttpErrorCheck -Body @{
        client_id = $client; grant_type = 'authorization_code'; code = 'none'; redirect_uri = $redirect; code_verifier = 'a' * 43
    }
    $text = if ($reply.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($reply.Content) } else { $reply.Content }
    Write-Output "discord: $redirect $($reply.StatusCode) $text"
}
