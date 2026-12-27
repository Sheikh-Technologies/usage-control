# Usage-control — Windows 10/11 1-click installer (100% local, zero telemetry)
param(
    [switch]$Autostart
)

$ErrorActionPreference = "Stop"
$InstallDir = Join-Path $env:LOCALAPPDATA "SheikhTechnologies\UsageControl"
$SourceDir = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "=== Installation de Usage-control (Sheikh Technologies) ===" -ForegroundColor Cyan

# 1. Verify Python 3
$PyCmd = $null
if (Get-Command py -ErrorAction SilentlyContinue) {
    $PyCmd = "py -3"
} elseif (Get-Command python -ErrorAction SilentlyContinue) {
    $PyCmd = "python"
} else {
    Write-Error "Python 3 est requis sur Windows (https://www.python.org/downloads/)."
    exit 1
}

# 2. Copy portable files
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
foreach ($item in @("usage_control.py", "Usage-control.cmd", "index.html", "app.css", "app.js")) {
    $src = Join-Path $SourceDir $item
    if (Test-Path $src) {
        Copy-Item -Force $src (Join-Path $InstallDir $item)
    }
}
if (Test-Path (Join-Path $SourceDir "assets")) {
    Copy-Item -Recurse -Force (Join-Path $SourceDir "assets") (Join-Path $InstallDir "assets")
}

# 3. Generate initial local snapshot (metadata only, zero prompt/secret)
Push-Location $InstallDir
Invoke-Expression "$PyCmd `"$InstallDir\usage_control.py`" --snapshot" | Out-Null
Pop-Location

# 4. Create Desktop shortcut
$WshShell = New-Object -ComObject WScript.Shell
$DesktopLnk = Join-Path ([Environment]::GetFolderPath("Desktop")) "Usage-control.lnk"
$Shortcut = $WshShell.CreateShortcut($DesktopLnk)
$Shortcut.TargetPath = Join-Path $InstallDir "Usage-control.cmd"
$Shortcut.WorkingDirectory = $InstallDir
$Shortcut.Description = "Usage-control by Sheikh Technologies (100% local)"
$Shortcut.Save()

# 5. Optional Startup shortcut
if ($Autostart) {
    $StartupDir = [Environment]::GetFolderPath("Startup")
    $StartupLnk = Join-Path $StartupDir "Usage-control.lnk"
    $StartSc = $WshShell.CreateShortcut($StartupLnk)
    $StartSc.TargetPath = Join-Path $InstallDir "Usage-control.cmd"
    $StartSc.WorkingDirectory = $InstallDir
    $StartSc.Save()
    Write-Host "Demarrage automatique Windows active." -ForegroundColor Green
}

Write-Host "Installe dans : $InstallDir" -ForegroundColor Green
Write-Host "Raccourci cree sur le Bureau : Usage-control" -ForegroundColor Green
Start-Process (Join-Path $InstallDir "Usage-control.cmd")
