# Build a signed Play Store app bundle for Orioni Gas.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$env:FLUTTER_ROOT = "C:\src\flutter"
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-17.0.20.101-hotspot"
$env:PATH = @(
  "C:\src\flutter\bin",
  "C:\src\flutter\bin\cache\dart-sdk\bin",
  "$env:JAVA_HOME\bin",
  "C:\Program Files\Git\cmd",
  "C:\Windows\System32",
  "C:\Windows",
  "C:\Windows\System32\WindowsPowerShell\v1.0"
) -join ";"

if (-not (Test-Path ".\android\key.properties")) {
  Write-Error "Missing android/key.properties — upload signing is not configured."
}
if (-not (Test-Path ".\android\app\upload-keystore.p12")) {
  Write-Error "Missing android/app/upload-keystore.p12 — upload keystore not found."
}

Write-Host "Building release app bundle..."
& "C:\src\flutter\bin\cache\dart-sdk\bin\dart.exe" `
  "C:\src\flutter\bin\cache\flutter_tools.snapshot" `
  build appbundle --release --dart-define-from-file=.env

$aab = ".\build\app\outputs\bundle\release\app-release.aab"
if (Test-Path $aab) {
  Write-Host ""
  Write-Host "SUCCESS: $((Resolve-Path $aab).Path)"
  Write-Host "Package: com.orionigas.orioni_gas_mobile"
  Write-Host "Version: see pubspec.yaml (currently 1.0.0+1)"
} else {
  Write-Error "Build finished but app-release.aab was not found."
}
