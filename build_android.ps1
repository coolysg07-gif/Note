# Build Android debug APK. Forces "Use Gradle Build" ON and verifies share-target support.
# Godot sometimes does not exit after the export is finished, so we watch the APK and stop our own Godot process.
# Paths are detected per PC. Override with env vars GODOT, JAVA_HOME, ANDROID_HOME if needed.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$apk = Join-Path $PSScriptRoot 'build\LinkNote.apk'

function First-Existing([string[]]$paths) {
    foreach ($p in $paths) { if ($p -and (Test-Path $p)) { return (Resolve-Path $p).Path } }
    return $null
}

# Godot 4.7.2 (console exe so we see the log). Non-mono build first.
$godot = First-Existing @(
    $env:GODOT,
    (Join-Path $PSScriptRoot '..\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'),
    'C:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe',
    'C:\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_win64_console.exe',
    'D:\git\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
)
if (-not $godot) { Write-Host '[FAIL] Godot 4.7.2 console exe not found. Set $env:GODOT to its path.'; exit 1 }

# JDK 17
if (-not ($env:JAVA_HOME -and (Test-Path "$env:JAVA_HOME\bin\java.exe"))) {
    $jdk = Get-ChildItem 'C:\Program Files\Microsoft', 'C:\Program Files\Eclipse Adoptium', 'C:\Program Files\Java' -Directory -ErrorAction SilentlyContinue |
        Where-Object Name -match '^jdk-?17' | Select-Object -First 1
    if (-not $jdk) { Write-Host '[FAIL] JDK 17 not found. Install: winget install Microsoft.OpenJDK.17'; exit 1 }
    $env:JAVA_HOME = $jdk.FullName
}

# Android SDK
$sdk = First-Existing @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, "$env:LOCALAPPDATA\Android\Sdk", 'D:\Android\sdk')
if (-not $sdk) { Write-Host '[FAIL] Android SDK not found. Set $env:ANDROID_HOME.'; exit 1 }
$env:ANDROID_HOME = $sdk
$env:ANDROID_SDK_ROOT = $sdk

# Export templates and the Gradle build template's engine library (not in git)
if (-not (Test-Path "$env:APPDATA\Godot\export_templates\4.7.2.stable\android_source.zip")) {
    Write-Host '[FAIL] Godot 4.7.2 export templates missing. Editor: Editor > Manage Export Templates > Download.'; exit 1
}
if (-not (Test-Path 'android\build\libs\debug\godot-lib.template_debug.aar')) {
    Write-Host '[FAIL] android\build\libs missing. Editor: Project > Install Android Build Template.'; exit 1
}
if (Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Godot*' -and $_.Path -ne $godot }) {
    Write-Host '[WARN] Godot editor is open. Close it if the build fails (it can overwrite export settings).'
}
Write-Host "Godot: $godot"
Write-Host "JDK:   $env:JAVA_HOME"
Write-Host "SDK:   $sdk"

$cfg = Join-Path $PSScriptRoot 'export_presets.cfg'
$text = [IO.File]::ReadAllText($cfg) -replace 'gradle_build/use_gradle_build=false', 'gradle_build/use_gradle_build=true'
[IO.File]::WriteAllText($cfg, $text, (New-Object Text.UTF8Encoding($false)))   # no BOM
New-Item -ItemType Directory -Force build | Out-Null
Remove-Item $apk -ErrorAction SilentlyContinue

function Test-ShareTarget([string]$path) {
    try {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $z = [IO.Compression.ZipFile]::OpenRead($path)
        $e = $z.GetEntry('AndroidManifest.xml')
        $r = New-Object IO.StreamReader($e.Open(), [Text.Encoding]::ASCII)
        $t = $r.ReadToEnd().Replace([string][char]0, '')
        $z.Dispose()
        return $t -match 'ShareTargetActivity'
    } catch { return $false }
}

Write-Host 'Building... (first build takes a few minutes)'
$p = Start-Process -FilePath $godot -ArgumentList '--headless', '--path', '.', '--export-debug', 'Android', 'build\LinkNote.apk' -PassThru -NoNewWindow
$deadline = (Get-Date).AddMinutes(15)
while ((Get-Date) -lt $deadline) {
    if ($p.HasExited) { break }
    if ((Test-Path $apk) -and (((Get-Date) - (Get-Item $apk).LastWriteTime).TotalSeconds -gt 20) -and ((Get-Item $apk).Length -gt 1MB)) {
        break   # APK finished writing; Godot is just not exiting
    }
    Start-Sleep -Seconds 3
}
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }

if (-not (Test-Path $apk)) { Write-Host '[FAIL] APK was not created'; exit 1 }
$size = [math]::Round((Get-Item $apk).Length / 1MB, 1)
if (Test-ShareTarget $apk) {
    Write-Host "[OK] share target included ($size MB)"
} else {
    Write-Host "[WARN] share target MISSING ($size MB) - Use Gradle Build was off"
    exit 2
}
Write-Host ''
Write-Host "Install: `"$sdk\platform-tools\adb.exe`" install -r build\LinkNote.apk"
Write-Host 'Open the app once after installing so it shows up in the share sheet.'
