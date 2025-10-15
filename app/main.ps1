# Winget Upgrade Helper
# Main script to orchestrate the winget package management tool

# Set error action preference
$ErrorActionPreference = 'Stop'

# Import all function files
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$functionFolders = @(
    "Functions/Logging",
    "Functions/Helpers",
    "Functions/PackageManagement",
    "Functions/Menu"
)

foreach ($folder in $functionFolders) {
    Write-Host "Checking folder: $folder" -ForegroundColor Cyan
    $fullFolderPath = Join-Path -Path $scriptDir -ChildPath $folder
    if (-not (Test-Path -Path $fullFolderPath)) {
        Write-Host "Folder not found: $fullFolderPath" -ForegroundColor Red
        continue
    }
    $functionFiles = Get-ChildItem -Path $fullFolderPath -Filter "*.ps1" -File -ErrorAction SilentlyContinue
    if ($functionFiles) {
        Write-Host "Found files in $folder : $($functionFiles.Name -join ', ')" -ForegroundColor Green
        foreach ($file in $functionFiles) {
            Write-Host "Importing: $($file.FullName)" -ForegroundColor Cyan
            try {
                . $file.FullName
            }
            catch {
                Write-Host "Failed to import $($file.FullName): $_" -ForegroundColor Red
            }
        }
    }
    else {
        Write-Host "No .ps1 files found in $folder" -ForegroundColor Yellow
    }
}

# Now that all functions are loaded, we can use them
# Global variables
$script:isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
$script:wingetPath = Get-Command winget -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
$script:logDir = Join-Path $scriptDir "logs"
$script:logFile = Join-Path $script:logDir "winget-helper_$(Get-Date -Format 'yyyyMMdd').log"
$script:defaultDownloadDir = Join-Path -Path (Get-DownloadsFolder) -ChildPath 'winget'
$script:EnableDebugLogging = $false  # Set to $true to enable debug output

# Ensure log directory exists
if (-not (Test-Path -Path $script:logDir)) {
    $null = New-Item -Path $script:logDir -ItemType Directory -Force
}


# Initialize logging
Write-Log "=== Winget Upgrade Helper Started ===" -Level INFO
Write-Log "Script started at $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -Level INFO
Write-Log "Running as admin: $($script:isAdmin)" -Level INFO
Write-Log "Winget path: $($script:wingetPath)" -Level DEBUG

# Clean up old logs (keep last 30 days by default)
Clear-OldLogs -DaysToKeep 30

# Main script execution
try {
    :mainLoop while ($true) {
        Show-MainMenu
        $selection = Read-Host "`nPlease make a selection (0-10)"

        # Clear any existing errors
        $Error.Clear()

        switch ($selection) {
            '0' { 
                # Exit the application cleanly
                break mainLoop
            }
            '1' { Invoke-ListAvailableUpdates; Pause-ForUser }
            '2' { Invoke-InstallSpecificUpdates; Pause-ForUser }
            '3' { Invoke-InstallAllUpdates; Pause-ForUser }
            '4' { Invoke-DownloadPendingUpdates; Pause-ForUser }
            '5' { Invoke-SearchAndDownloadPackage; Pause-ForUser }
            '6' { Invoke-ExportUpdatesToCsv; Pause-ForUser }
            '7' { Invoke-DownloadUsingCsv; Pause-ForUser }
            '8' { Invoke-InstallOfflinePackagesFromCsv; Pause-ForUser }
            '9' { Invoke-SearchAndInstallPackage; Pause-ForUser }
            '10' { Invoke-CheckWingetVersion; Pause-ForUser }
            '11' { Invoke-ViewLogs; Pause-ForUser }
            default {
                Write-Host "Invalid selection. Please try again." -ForegroundColor Red
                Start-Sleep -Seconds 1
            }
        }
    }
    
    Write-Host "`nThank you for using Winget Upgrade Helper!" -ForegroundColor Green
}
catch {
    Write-Host "`nAn error occurred: $_" -ForegroundColor Red
    if ($_.Exception.InnerException) {
        Write-Host "Inner exception: $($_.Exception.InnerException.Message)" -ForegroundColor Red
    }
    Write-Host "`nStack trace:" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor Red
    Pause-ForUser
}