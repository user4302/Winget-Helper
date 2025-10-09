# Set execution policy for this process to bypass restrictions
Set-ExecutionPolicy Bypass -Scope Process -Force -ErrorAction SilentlyContinue
<#
.SYNOPSIS
    Installs the Winget Upgrade Helper (wuh) for easy command-line access

.DESCRIPTION
    This script will:
    1. Create a Scripts directory if it doesn't exist
    2. Download the latest wuh.ps1 script
    3. Create a wuh.cmd wrapper
    4. Add the Scripts directory to the user's PATH if needed
#>

# Configuration
$scriptName = "wuh"
# Add timestamp to URL to prevent caching
$timestamp = Get-Date -Format "yyyyMMddHHmmss"
$scriptUrl = "https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper/-/raw/main/winget-upgrade-helper.ps1?t=$timestamp"
# Use local app data instead of Program Files to avoid needing admin
$targetDir = "$env:LOCALAPPDATA\winget-upgrade-helper"
$psScriptPath = Join-Path -Path $targetDir -ChildPath "$scriptName.ps1"
$batchPath = Join-Path -Path $targetDir -ChildPath "$scriptName.cmd"

# Ensure target directory exists
if (-not (Test-Path -Path $targetDir)) {
    Write-Host "Creating directory: $targetDir" -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
}

# Download the script
Write-Host "Downloading $scriptName.ps1..." -ForegroundColor Cyan
try {
    Invoke-WebRequest -Uri $scriptUrl -OutFile $psScriptPath -ErrorAction Stop
    Write-Host "Downloaded $scriptName.ps1 successfully" -ForegroundColor Green
}
catch {
    Write-Host "Error downloading $scriptName.ps1: $_" -ForegroundColor Red
    exit 1
}

# Create batch file wrapper
$batchContent = @"
@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0$scriptName.ps1" %*
"@

$batchContent | Out-File -FilePath $batchPath -Encoding ASCII
Write-Host "Created $scriptName.cmd wrapper" -ForegroundColor Green

# Add to PATH if needed
$currentPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($currentPath -notlike "*$targetDir*") {
    Write-Host "Adding $targetDir to your user PATH..." -ForegroundColor Cyan
    [Environment]::SetEnvironmentVariable('Path', "$currentPath;$targetDir", 'User')
    $env:Path = [System.Environment]::GetEnvironmentVariable('Path', 'Machine') + ";" + [System.Environment]::GetEnvironmentVariable('Path', 'User')
    Write-Host "Added $targetDir to your user PATH" -ForegroundColor Green
}

Write-Host "`nInstallation complete!" -ForegroundColor Green
Write-Host "You can now run '$scriptName' from any terminal" -ForegroundColor Green
Write-Host "Restart any open terminals for PATH changes to take effect" -ForegroundColor Yellow