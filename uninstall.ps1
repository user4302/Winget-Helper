# Set execution policy for this process to bypass restrictions
Set-ExecutionPolicy Bypass -Scope Process -Force -ErrorAction SilentlyContinue
<#
.SYNOPSIS
    Uninstalls the Winget Upgrade Helper (wuh)

.DESCRIPTION
    This script will:
    1. Remove all installed files and directories
    2. Clean up the installation directory
    3. Remove the installation directory from PATH
#>

# Configuration
$scriptName = "wuh"
$targetDir = "$env:LOCALAPPDATA\winget-upgrade-helper"
$batchPath = Join-Path -Path $targetDir -ChildPath "$scriptName.cmd"
$appDir = Join-Path -Path $targetDir -ChildPath "app"

# Track if we removed anything
$filesRemoved = $false

# Remove the app directory if it exists
if (Test-Path -Path $appDir) {
    try {
        Remove-Item -Path $appDir -Recurse -Force
        Write-Host "Removed application files from: $appDir" -ForegroundColor Green
        $filesRemoved = $true
    }
    catch {
        Write-Host "Error removing application files: $_" -ForegroundColor Red
        exit 1
    }
}

# Remove the batch file
if (Test-Path -Path $batchPath) {
    try {
        Remove-Item -Path $batchPath -Force
        Write-Host "Removed launcher: $batchPath" -ForegroundColor Green
        $filesRemoved = $true
    }
    catch {
        Write-Host "Error removing launcher: $_" -ForegroundColor Red
        exit 1
    }
}

# Remove the target directory if empty
if (Test-Path -Path $targetDir) {
    $items = Get-ChildItem -Path $targetDir -Force -ErrorAction SilentlyContinue
    if ($null -eq $items -or $items.Count -eq 0) {
        try {
            Remove-Item -Path $targetDir -Force -ErrorAction Stop
            Write-Host "Removed directory: $targetDir" -ForegroundColor Green
        }
        catch {
            Write-Host "Warning: Could not remove directory $targetDir : $_" -ForegroundColor Yellow
        }
    } else {
        Write-Host "Directory not empty, keeping: $targetDir" -ForegroundColor Yellow
        Write-Host "Remaining items: $($items.Name -join ', ')" -ForegroundColor Yellow
    }
}

# Remove from PATH
$currentPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($currentPath -like "*$targetDir*") {
    $newPath = ($currentPath -split ';' | Where-Object { $_ -ne $targetDir -and $_ -ne "" }) -join ';'
    try {
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        Write-Host "Removed $targetDir from your user PATH" -ForegroundColor Green
        Write-Host "Restart any open terminals for PATH changes to take effect" -ForegroundColor Yellow
    }
    catch {
        Write-Host "Error updating PATH: $_" -ForegroundColor Red
        Write-Host "You may need to manually remove $targetDir from your PATH" -ForegroundColor Yellow
    }
}

if (-not $filesRemoved) {
    Write-Host "No $scriptName files were found to remove" -ForegroundColor Yellow
} else {
    Write-Host "`nUninstallation complete!" -ForegroundColor Green
}
