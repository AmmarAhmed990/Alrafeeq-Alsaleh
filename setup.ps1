# Builds the Android APK. Run from PowerShell inside the unzipped folder:
#   powershell -ExecutionPolicy Bypass -File .\setup.ps1
# Needs Flutter installed (flutter doctor should show Android toolchain OK).

$ErrorActionPreference = 'Stop'

function Run {
  $cmd = $args[0]
  $rest = @()
  if ($args.Count -gt 1) { $rest = $args[1..($args.Count - 1)] }
  & $cmd @rest
  if ($LASTEXITCODE -ne 0) { throw "Command failed: $($args -join ' ')" }
}

$src = $PSScriptRoot
$parent = Split-Path $src -Parent
$projName = 'alrafeeq_alsaleh'
$proj = Join-Path $parent $projName

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw 'Flutter is not installed or not in PATH. Install it from flutter.dev, then open a new PowerShell.'
}

Set-Location $parent
if (-not (Test-Path $proj)) {
  Run flutter create --org com.alrafeeq --project-name $projName --platforms android $projName
}
Set-Location $proj

Run flutter pub add "supabase_flutter:2.18.3" shared_preferences url_launcher http google_fonts
Run flutter pub add flutter_localizations --sdk=flutter

# Replace the sample app with ours
if (Test-Path 'lib') { Remove-Item -Recurse -Force 'lib' }
Copy-Item -Recurse (Join-Path $src 'lib') 'lib'

# Quran data folder. Keep an existing pages.json if you already put one there.
if (-not (Test-Path 'assets\quran')) { New-Item -ItemType Directory -Path 'assets\quran' | Out-Null }
$localPages = Join-Path $src 'assets\quran\pages.json'
$targetPages = 'assets\quran\pages.json'
if (Test-Path $localPages) { Copy-Item $localPages $targetPages -Force }
foreach ($d in 'hadith', 'quran_ar', 'quran_en') { Copy-Item -Recurse -Force (Join-Path $src "assets\$d") 'assets' }

$utf8 = New-Object System.Text.UTF8Encoding($false)

# pubspec: declare the assets folder
$pub = (Resolve-Path 'pubspec.yaml').Path
$py = [System.IO.File]::ReadAllText($pub, $utf8)
if ($py -notmatch 'assets/quran/') {
  $py = $py -replace 'uses-material-design: true', ("uses-material-design: true`n`n  assets:`n    - assets/quran/`n    - assets/quran_ar/`n    - assets/quran_en/`n    - assets/hadith/")
  [System.IO.File]::WriteAllText($pub, $py, $utf8)
}

# Android: internet permission (needed in release builds) and app name
$manifest = (Resolve-Path 'android\app\src\main\AndroidManifest.xml').Path
$text = [System.IO.File]::ReadAllText($manifest, $utf8)
if ($text -notmatch 'android.permission.INTERNET') {
  $text = $text -replace '<application', ('<uses-permission android:name="android.permission.INTERNET"/>' + "`n    " + '<application')
}
$text = $text -replace 'android:label="[^"]*"', 'android:label="الرفيق الصالح"'
[System.IO.File]::WriteAllText($manifest, $text, $utf8)

Run flutter build apk --release

$apk = Join-Path $proj 'build\app\outputs\flutter-apk\app-release.apk'
if (Test-Path $apk) {
  Write-Host ''
  Write-Host 'Done. Send this file to your friends:' -ForegroundColor Green
  Write-Host $apk
} else {
  throw 'Build finished but the APK was not found.'
}
