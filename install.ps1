# Set execution policy for this process to bypass restrictions
Set-ExecutionPolicy Bypass -Scope Process -Force -ErrorAction SilentlyContinue
<#
.SYNOPSIS
    Installs the Winget Upgrade Helper (wuh) for easy command-line access

.DESCRIPTION
    This script will:
    1. Create a target directory in %LOCALAPPDATA%
    2. Download and extract the app folder contents
    3. Create a wuh.cmd wrapper
    4. Add the directory to the user's PATH if needed
#>

# Configuration
$scriptName = "wuh"
$repoBaseUrl = "https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper/-/raw/main/app"
$targetDir = "$env:LOCALAPPDATA\winget-upgrade-helper"
$batchPath = Join-Path -Path $targetDir -ChildPath "$scriptName.cmd"

# Function to download a file from the repository
function Get-RepoFile {
    param (
        [string]$relativePath
    )
    $url = "$repoBaseUrl/$relativePath"
    $targetPath = Join-Path -Path $targetDir -ChildPath $relativePath
    
    # Ensure target directory exists
    $targetDirPath = Split-Path -Parent $targetPath
    if (-not (Test-Path -Path $targetDirPath)) {
        New-Item -ItemType Directory -Path $targetDirPath -Force | Out-Null
    }
    
    Write-Host "Downloading $relativePath..." -ForegroundColor Cyan
    try {
        Invoke-WebRequest -Uri $url -OutFile $targetPath -ErrorAction Stop
    }
    catch {
        Write-Host "Error downloading $relativePath : $_" -ForegroundColor Red
        exit 1
    }
}

# Function to create the run.ps1 launcher
function New-RunLauncher {
    $runScriptContent = @'
# This launcher script handles the execution policy and runs the main script
# Set execution policy for this process only
$ErrorActionPreference = 'Stop'

try {
    # Run the main script with bypassed execution policy
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\main.ps1" @args
    exit $LASTEXITCODE
}
catch {
    Write-Host "Error: $_" -ForegroundColor Red
    exit 1
}
'@

    $runScriptPath = Join-Path -Path $targetDir -ChildPath 'run.ps1'
    $runScriptContent | Out-File -FilePath $runScriptPath -Encoding UTF8 -Force
    Write-Host "Created run.ps1 launcher" -ForegroundColor Green
}

# Ensure target directory exists
if (-not (Test-Path -Path $targetDir)) {
    Write-Host "Creating directory: $targetDir" -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
}

# Download app folder structure and files
$appFiles = @(
    "run.ps1",
    "main.ps1",
    "Functions/Helpers/Get-DownloadDirectory.ps1",
    "Functions/Helpers/Get-DownloadsFolder.ps1",
    "Functions/Helpers/Pause-ForUser.ps1",
    "Functions/Helpers/Test-IsAdmin.ps1",
    "Functions/Helpers/Test-WingetAvailable.ps1",
    "Functions/Logging/Clear-OldLogs.ps1",
    "Functions/Logging/Invoke-ViewLogs.ps1",
    "Functions/Logging/Write-Log.ps1",
    "Functions/Menu/Invoke-CheckWingetVersion.ps1",
    "Functions/Menu/Invoke-DownloadPendingUpdates.ps1",
    "Functions/Menu/Invoke-ImportUpdatesFromCsv.ps1",
    "Functions/Menu/Invoke-InstallOfflinePackagesFromCsv.ps1",
    "Functions/Menu/Show-MainMenu.ps1",
    "Functions/PackageManagement/Download-OfflineInstallers.ps1",
    "Functions/PackageManagement/Get-AvailableUpdates.ps1",
    "Functions/PackageManagement/Install-OfflinePackages.ps1",
    "Functions/PackageManagement/Install-SelectedPackages.ps1",
    "Functions/PackageManagement/Invoke-DownloadUsingCsv.ps1",
    "Functions/PackageManagement/Invoke-ExportUpdatesToCsv.ps1",
    "Functions/PackageManagement/Invoke-InstallAllUpdates.ps1",
    "Functions/PackageManagement/Invoke-InstallFromCsv.ps1",
    "Functions/PackageManagement/Invoke-InstallSpecificUpdates.ps1",
    "Functions/PackageManagement/Invoke-ListAvailableUpdates.ps1",
    "Functions/PackageManagement/Invoke-SearchAndDownloadPackage.ps1"
)

foreach ($file in $appFiles) {
    Get-RepoFile -relativePath $file
}

# Create the run.ps1 launcher
New-RunLauncher

# Create the wuh.cmd wrapper
$batchContent = "@echo off`r`n"
$batchContent += "@powershell -NoProfile -ExecutionPolicy Bypass -File `"%~dp0run.ps1`" %*"
$batchContent | Out-File -FilePath $batchPath -Encoding ASCII -Force
Write-Host "Created $scriptName.cmd launcher" -ForegroundColor Green

# Add to PATH if needed
$currentPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($currentPath -notlike "*$targetDir*") {
    Write-Host "Adding $targetDir to your user PATH..." -ForegroundColor Cyan
    [Environment]::SetEnvironmentVariable('Path', "$currentPath;$targetDir", 'User')
    Write-Host "Added $targetDir to your user PATH" -ForegroundColor Green
}

Write-Host "`nInstallation complete!" -ForegroundColor Green
Write-Host "You can now run '$scriptName' from any terminal" -ForegroundColor Green
Write-Host "Restart any open terminals for PATH changes to take effect" -ForegroundColor Yellow