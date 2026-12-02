# Build Android debug APK. Forces "Use Gradle Build" ON and verifies share-target support.
# Godot sometimes does not exit after the export is finished, so we watch the APK and stop our own Godot process.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$godot = Join-Path $PSScriptRoot '..\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$apk = Join-Path $PSScriptRoot 'build\LinkNote.apk'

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
Write-Host 'Install: D:\Android\sdk\platform-tools\adb.exe install -r build\LinkNote.apk'
Write-Host 'Open the app once after installing so it shows up in the share sheet.'
