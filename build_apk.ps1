# Run from the corrected Kharcha directory (after installing Flutter/Android SDK).
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
function Run-Flutter {
    & flutter @args
    if ($LASTEXITCODE -ne 0) { throw "Flutter command failed with exit code $LASTEXITCODE." }
}
Run-Flutter pub get
Run-Flutter analyze --no-fatal-infos
Run-Flutter test
Run-Flutter build apk --debug --no-pub
$apk = Join-Path $PSScriptRoot "build\app\outputs\flutter-apk\app-debug.apk"
if (!(Test-Path $apk)) { throw "APK not found." }
Write-Host "APK: $apk"
