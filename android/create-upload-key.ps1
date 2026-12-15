# Makes the app's upload key for Google Play, once. Run it from PowerShell:
#   powershell -ExecutionPolicy Bypass -File android\create-upload-key.ps1
# It asks for a password, then writes android\upload-keystore.jks and android\key.properties.
# Both stay out of git. Keep a copy of the .jks file and the password somewhere safe:
# every future update of the app on Google Play must be signed with this key.

$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$store = Join-Path $here "upload-keystore.jks"
$props = Join-Path $here "key.properties"

if (Test-Path $store) { Write-Host "A key already exists at $store. Nothing was changed."; exit 1 }

$keytool = "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe"
if (-not (Test-Path $keytool)) { $keytool = "keytool" }

function Read-Plain($prompt) {
    $secure = Read-Host $prompt -AsSecureString
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

$first = Read-Plain "Choose a password for the key (6 or more letters and digits)"
$second = Read-Plain "Type it again"
if ($first -ne $second) { Write-Host "The two passwords did not match. Run the script again."; exit 1 }
if ($first.Length -lt 6 -or $first -notmatch '^[A-Za-z0-9]+$') { Write-Host "Use 6 or more letters and digits only. Run the script again."; exit 1 }

$env:NEETORA_KEY_PASS = $first
try {
    & $keytool -genkeypair -v -keystore $store -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 `
        -alias upload -dname "CN=Neetora, O=Neetora, C=IN" -storepass:env NEETORA_KEY_PASS -keypass:env NEETORA_KEY_PASS | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "keytool failed" }
} finally { Remove-Item Env:NEETORA_KEY_PASS }

$lines = @("storePassword=$first", "keyPassword=$first", "keyAlias=upload", "storeFile=upload-keystore.jks")
[IO.File]::WriteAllLines($props, $lines)
Write-Host ""
Write-Host "Done. Created:"
Write-Host "  $store"
Write-Host "  $props"
Write-Host "Back up the .jks file and remember the password."
