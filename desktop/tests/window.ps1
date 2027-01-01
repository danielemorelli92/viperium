# What the tests of the app from the Store share: its package, its window and
# the controls of the page.
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
$name = 'DanieleMorelli.Viperium'

function Wait-For([string]$What, [scriptblock]$Test, [int]$Seconds = 40) {
    foreach ($turn in 1..($Seconds * 2)) {
        $found = & $Test
        if ($found) { Write-Host "ok: $What"; return $found }
        Start-Sleep -Milliseconds 500
    }
    # The names of the people on Discord stay out of the public logs.
    if (-not $Private) {
        Save-Picture 'failed'
        Get-Names | ForEach-Object { Write-Host "shown: $_" }
    }
    throw "Not seen: $What"
}
function Get-Store { Get-Process Viperium -ErrorAction Ignore }
function Get-Window { Get-Store | Where-Object { $_.MainWindowHandle -and $_.MainWindowTitle -eq 'Viperium' } | Select-Object -First 1 }
function Get-Controls {
    $app = Get-Window
    if (-not $app) { return }
    [Windows.Automation.AutomationElement]::FromHandle($app.MainWindowHandle).FindAll('Descendants', [Windows.Automation.Condition]::TrueCondition)
}
function Get-Names { Get-Controls | ForEach-Object { $_.Current.Name } | Where-Object { $_ } }
function Find-Text([string]$Text) { Get-Names | Where-Object { $_ -like "*$Text*" } | Select-Object -First 1 }
function Find-Button([string]$Text) {
    Get-Controls | Where-Object { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Button' -and $_.Current.Name -like "*$Text*" } | Select-Object -First 1
}
function Invoke-Button([string]$Text) {
    $button = Wait-For "button $Text" { Find-Button $Text }
    # A button that stays pressed (`aria-pressed`) is a switch for Windows.
    $pattern = $null
    if ($button.TryGetCurrentPattern([Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) { $pattern.Toggle() }
    else { $button.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke() }
}
function Find-Switch([string]$Text) {
    $pattern = $null
    foreach ($control in Get-Controls) {
        if ($control.Current.Name -eq $Text -and $control.TryGetCurrentPattern([Windows.Automation.TogglePattern]::Pattern, [ref]$pattern)) { return $pattern }
    }
}
function Save-Picture([string]$File) {
    if (-not $Pictures) { return }
    try {
        New-Item -ItemType Directory -Force $Pictures | Out-Null
        $area = [Windows.Forms.SystemInformation]::VirtualScreen
        $picture = [Drawing.Bitmap]::new($area.Width, $area.Height)
        [Drawing.Graphics]::FromImage($picture).CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
        $picture.Save((Join-Path (Resolve-Path $Pictures) "$File.png"))
    } catch { Write-Host "no picture: $_" }
}
function Start-Store { Start-Process "shell:AppsFolder\$((Get-AppxPackage $name).PackageFamilyName)!Viperium" }

function Protect-Package([string]$Path) {
    # The Store signs the package; here a certificate made on the spot does.
    $signed = Join-Path ([IO.Path]::GetTempPath()) 'signed.msix'
    Copy-Item $Path $signed
    $publisher = ([xml](Get-Content "$PSScriptRoot\..\store\AppxManifest.xml" -Raw)).Package.Identity.Publisher
    $certificate = New-SelfSignedCertificate -Type Custom -Subject $publisher -KeyUsage DigitalSignature -CertStoreLocation Cert:\CurrentUser\My `
        -TextExtension '2.5.29.37={text}1.3.6.1.5.5.7.3.3', '2.5.29.19={text}'
    $public = Export-Certificate -Cert $certificate -FilePath "$signed.cer"
    Import-Certificate $public.FullName -CertStoreLocation Cert:\LocalMachine\TrustedPeople | Out-Null
    $tool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\signtool.exe" | Select-Object -Last 1
    & $tool sign /fd SHA256 /sha1 $certificate.Thumbprint $signed | Out-Null
    $signed
}
