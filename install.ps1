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
$repoBaseUrl = "https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper"
$targetDir = "$env:LOCALAPPDATA\winget-upgrade-helper"
$envPath = $targetDir  # This will be added to the PATH
$batchPath = Join-Path -Path $targetDir -ChildPath "$scriptName.cmd"
$appDir = Join-Path -Path $targetDir -ChildPath "app"

# Repository paths
$runScriptUrl = "$repoBaseUrl/-/raw/main/run.ps1"
$appBaseUrl = "$repoBaseUrl/-/raw/main/app"

# Function to download a file from the repository
function Get-RepoFile {
    param (
        [string]$relativePath,
        [string]$baseUrl = $appBaseUrl
    )
    
    $url = "$baseUrl/$relativePath"
    $targetPath = if ($baseUrl -eq $appBaseUrl) {
        Join-Path -Path $appDir -ChildPath (Split-Path -Path $relativePath -Leaf)
    }
    else {
        Join-Path -Path $targetDir -ChildPath (Split-Path -Path $relativePath -Leaf)
    }
    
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

# Function to install PowerShellGet if not available
function Install-PowerShellGetIfNeeded {
    try {
        # Check if PowerShellGet is already installed
        $psGet = Get-Module -ListAvailable -Name PowerShellGet -ErrorAction Stop
        
        if (-not $psGet -or ($psGet.Version -lt [Version]'2.2.5')) {
            Write-Host "Installing/Updating PowerShellGet..." -ForegroundColor Cyan
            
            # Install NuGet provider if needed
            if (-not (Get-PackageProvider -Name NuGet -ErrorAction SilentlyContinue)) {
                Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser | Out-Null
            }
            
            # Install or update PowerShellGet
            Install-Module -Name PowerShellGet -Force -AllowClobber -Scope CurrentUser -SkipPublisherCheck -ErrorAction Stop
            
            # Import the module to make it available in the current session
            Import-Module PowerShellGet -Force -ErrorAction Stop
            
            Write-Host "PowerShellGet installed/updated successfully" -ForegroundColor Green
        }
        return $true
    }
    catch {
        Write-Host "Warning: Failed to install/update PowerShellGet: $_" -ForegroundColor Yellow
        return $false
    }
}

# Function to create the run.ps1 launcher
function New-RunLauncher {
    $runScriptContent = @'
# This launcher script handles the execution policy and runs the main script
# Set execution policy for this process only
$ErrorActionPreference = 'Stop'

# Set the working directory to the script's directory
$scriptPath = $PSScriptRoot
$mainScriptPath = Join-Path -Path $scriptPath -ChildPath "app\main.ps1"

try {
    # Run the main script with bypassed execution policy
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$mainScriptPath" @args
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

# Ensure PowerShellGet is installed first
Write-Host "Checking for PowerShellGet..." -ForegroundColor Cyan
if (-not (Install-PowerShellGetIfNeeded)) {
    Write-Host "Warning: PowerShellGet installation failed. Some features may not work correctly." -ForegroundColor Yellow
}

# Ensure target directory exists
if (-not (Test-Path -Path $targetDir)) {
    Write-Host "Creating directory: $targetDir" -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
}

# Clean up existing installation (except PowerShell modules)
if (Test-Path -Path $targetDir) {
    Write-Host "Removing existing installation..." -ForegroundColor Yellow
    try {
        # Remove everything except PowerShell modules
        Get-ChildItem -Path $targetDir -Exclude 'PowerShell','WindowsPowerShell' | 
            Remove-Item -Recurse -Force -ErrorAction Stop
        Write-Host "Removed existing installation files" -ForegroundColor Green
    }
    catch {
        Write-Host "Warning: Could not remove all existing files: $_" -ForegroundColor Yellow
    }
}

# Create app directory
New-Item -ItemType Directory -Path $appDir -Force | Out-Null
Write-Host "Created app directory" -ForegroundColor Green

# Create run.ps1 launcher (after cleanup to ensure it's not deleted)
New-RunLauncher

# Download app files from repository
$appFiles = @(
    "main.ps1",
    "Functions/Helpers/Get-DownloadDirectory.ps1",
    "Functions/Helpers/Get-DownloadsFolder.ps1",
    "Functions/Helpers/Install-PowerShellGet.ps1",
    "Functions/Helpers/Pause-ForUser.ps1",
    "Functions/Helpers/Test-ConsoleGuiTools.ps1",
    "Functions/Helpers/Test-IsAdmin.ps1",
    "Functions/Helpers/Test-WingetAvailable.ps1",
    "Functions/Logging/Clear-OldLogs.ps1",
    "Functions/Logging/Invoke-ViewLogs.ps1",
    "Functions/Logging/Write-Log.ps1",
    "Functions/Menu/Invoke-CheckWingetVersion.ps1",
    "Functions/Menu/Invoke-ImportUpdatesFromCsv.ps1",
    "Functions/Menu/Invoke-InstallOfflinePackagesFromCsv.ps1",
    "Functions/Menu/Show-MainMenu.ps1",
    "Functions/Menu/Invoke-DownloadPendingUpdates.ps1",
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
    "Functions/PackageManagement/Invoke-SearchAndDownloadPackage.ps1",
    "Functions/PackageManagement/Invoke-SearchAndInstallPackage.ps1"
)

# Create necessary subdirectories first
$subDirs = $appFiles | ForEach-Object { 
    $dir = Split-Path -Parent $_
    if ($dir) { Join-Path -Path $appDir -ChildPath $dir }
} | Where-Object { $_ -ne $null } | Select-Object -Unique

foreach ($dir in $subDirs) {
    if (-not (Test-Path -Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Write-Host "Created directory: $dir" -ForegroundColor Cyan
    }
}

# Create all necessary directories first
foreach ($dir in $subDirs) {
    if (-not (Test-Path -Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Write-Host "Created directory: $dir" -ForegroundColor Cyan
    }
}

# Download each file
foreach ($file in $appFiles) {
    $targetFile = Join-Path -Path $appDir -ChildPath $file
    $fileUrl = "$appBaseUrl/$file"
    
    # Ensure the target directory exists
    $targetDir = Split-Path -Parent $targetFile
    if (-not (Test-Path -Path $targetDir)) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    }
    
    Write-Host "Downloading $file..." -ForegroundColor Cyan
    try {
        # Download file with explicit UTF-8 encoding and proper line endings
        $fileContent = Invoke-WebRequest -Uri $fileUrl -UseBasicParsing -ErrorAction Stop
        # Convert line endings to CRLF for Windows compatibility
        $content = $fileContent.Content -replace "`r?`n", "`r`n"
        # Save with UTF-8 encoding and proper line endings
        [System.IO.File]::WriteAllText($targetFile, $content, [System.Text.Encoding]::UTF8)
        Write-Host "  ✓ Downloaded $file" -ForegroundColor Green
    }
    catch {
        Write-Host "  ✗ Error downloading $file : $_" -ForegroundColor Red
        # Don't exit on error, continue with other files
    }
}

# Ensure run.ps1 is executable

# Create the wuh.cmd wrapper
$batchContent = "@echo off`r`n"
$batchContent += "@powershell -NoProfile -ExecutionPolicy Bypass -File `"%~dp0run.ps1`" %*"
$batchContent | Out-File -FilePath $batchPath -Encoding ASCII -Force
Write-Host "Created $scriptName.cmd launcher" -ForegroundColor Green

# Add to PATH if needed
$currentPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($currentPath -notlike "*$envPath*") {
    Write-Host "Adding $envPath to your user PATH..." -ForegroundColor Cyan
    [Environment]::SetEnvironmentVariable('Path', "$currentPath;$envPath", 'User')
    Write-Host "Added $envPath to your user PATH" -ForegroundColor Green
}
else {
    Write-Host "$envPath is already in your user PATH" -ForegroundColor Green
}

Write-Host "`nInstallation complete!" -ForegroundColor Green
Write-Host "You can now run '$scriptName' from any terminal" -ForegroundColor Green
Write-Host "Restart any open terminals for PATH changes to take effect" -ForegroundColor Yellow