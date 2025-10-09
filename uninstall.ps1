# Set execution policy for this process to bypass restrictions
Set-ExecutionPolicy Bypass -Scope Process -Force -ErrorAction SilentlyContinue

#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Uninstalls the Winget Upgrade Helper (wuh)

.DESCRIPTION
    This script will:
    1. Remove the wuh.ps1 and wuh.cmd files
    2. Clean up the Scripts directory if empty
    3. Remove the Scripts directory from PATH if needed
#>

# Configuration
$scriptName = "wuh"
$targetDir = "$env:USERPROFILE\Scripts"
$psScriptPath = Join-Path -Path $targetDir -ChildPath "$scriptName.ps1"
$batchPath = Join-Path -Path $targetDir -ChildPath "$scriptName.cmd"

# Remove script files
$filesRemoved = $false

if (Test-Path -Path $psScriptPath) {
    Remove-Item -Path $psScriptPath -Force
    Write-Host "Removed $psScriptPath" -ForegroundColor Green
    $filesRemoved = $true
}

if (Test-Path -Path $batchPath) {
    Remove-Item -Path $batchPath -Force
    Write-Host "Removed $batchPath" -ForegroundColor Green
    $filesRemoved = $true
}

# Remove directory if empty
if (Test-Path -Path $targetDir) {
    $items = Get-ChildItem -Path $targetDir -Force
    if ($items.Count -eq 0) {
        Remove-Item -Path $targetDir -Force
        Write-Host "Removed empty directory: $targetDir" -ForegroundColor Green
        
        # Remove from PATH if directory was removed
        $currentPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $newPath = ($currentPath -split ';' | Where-Object { $_ -ne $targetDir }) -join ';'
        if ($currentPath -ne $newPath) {
            [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
            Write-Host "Removed $targetDir from your user PATH" -ForegroundColor Green
            Write-Host "Restart any open terminals for PATH changes to take effect" -ForegroundColor Yellow
        }
    } else {
        Write-Host "$targetDir is not empty, keeping it in PATH" -ForegroundColor Yellow
    }
}

if (-not $filesRemoved) {
    Write-Host "No $scriptName files were found to remove" -ForegroundColor Yellow
} else {
    Write-Host "`nUninstallation complete!" -ForegroundColor Green
}
