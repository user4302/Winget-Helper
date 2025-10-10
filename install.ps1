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

# Download run.ps1 from the root of the repository
Write-Host "Downloading run.ps1..." -ForegroundColor Cyan
try {
    $runScriptContent = Invoke-WebRequest -Uri $runScriptUrl -UseBasicParsing -ErrorAction Stop
    $runScriptContent.Content | Out-File -FilePath (Join-Path -Path $targetDir -ChildPath "run.ps1") -Encoding UTF8 -Force
    Write-Host "Downloaded run.ps1" -ForegroundColor Green
}
catch {
    Write-Host "Error downloading run.ps1 : $_" -ForegroundColor Red
    exit 1
}

# Clean up existing installation
if (Test-Path -Path $appDir) {
    Write-Host "Removing existing installation..." -ForegroundColor Yellow
    try {
        Remove-Item -Path "$appDir\*" -Recurse -Force -ErrorAction Stop
        Write-Host "Removed existing installation files" -ForegroundColor Green
    }
    catch {
        Write-Host "Warning: Could not remove all existing files: $_" -ForegroundColor Yellow
    }
}

# Create app directory
New-Item -ItemType Directory -Path $appDir -Force | Out-Null
Write-Host "Created app directory" -ForegroundColor Green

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
# Point to the directory containing the launcher (parent of app directory)
$pathToAdd = $targetDir.TrimEnd('\')
if ($pathToAdd -like '*\app') {
    $pathToAdd = Split-Path -Parent $pathToAdd
}
$pathIncluded = $false

# Check if path already exists in PATH (with or without trailing backslash)
$pathParts = $currentPath -split ';' | ForEach-Object { $_.TrimEnd('\') }
$normalizedPathToAdd = $pathToAdd.TrimEnd('\')

if ($pathParts -contains $normalizedPathToAdd) {
    Write-Host "✓ $normalizedPathToAdd is already in your user PATH" -ForegroundColor Green
    $pathIncluded = $true
}

if (-not $pathIncluded) {
    Write-Host "Adding $pathToAdd to your user PATH..." -ForegroundColor Cyan
    try {
        # Add to PATH if it's not empty and doesn't end with a semicolon
        $newPath = if ($currentPath -and -not $currentPath.EndsWith(';')) {
            "$currentPath;$normalizedPathToAdd"
        } else {
            "$currentPath$normalizedPathToAdd"
        }
        
        # Update the PATH
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        
        # Verify the update
        $updatedPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        if ($updatedPath -like "*$normalizedPathToAdd*") {
            Write-Host "✓ Added $normalizedPathToAdd to your user PATH" -ForegroundColor Green
        } else {
            Write-Host "! PATH update may not have been successful. Please check your PATH manually." -ForegroundColor Yellow
            Write-Host "  You may need to add this to your PATH: $normalizedPathToAdd" -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "! Failed to update PATH: $_" -ForegroundColor Red
        Write-Host "  Please add this directory to your PATH manually: $normalizedPathToAdd" -ForegroundColor Yellow
    }
}

Write-Host "`nInstallation complete!" -ForegroundColor Green
Write-Host "You can now run '$scriptName' from any terminal" -ForegroundColor Green
Write-Host "Restart any open terminals for PATH changes to take effect" -ForegroundColor Yellow