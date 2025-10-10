# This launcher script runs the main script with proper working directory
$ErrorActionPreference = 'Stop'

# Get the directory where this script is located
$scriptDir = $PSScriptRoot
$appDir = Join-Path -Path $scriptDir -ChildPath "app"
$mainScriptPath = Join-Path -Path $appDir -ChildPath "main.ps1"

# Check if main.ps1 exists
if (-not (Test-Path $mainScriptPath)) {
    Write-Host "Error: Could not find main.ps1 at $mainScriptPath" -ForegroundColor Red
    Write-Host "Current directory: $PWD" -ForegroundColor Yellow
    Write-Host "Script directory: $scriptDir" -ForegroundColor Yellow
    Write-Host "App directory: $appDir" -ForegroundColor Yellow
    Write-Host "Main script path: $mainScriptPath" -ForegroundColor Yellow
    exit 1
}

# Change to the app directory to ensure relative paths work
Set-Location -Path $appDir

try {
    # Dot-source the main script to run in the same scope
    . $mainScriptPath @args
    exit $LASTEXITCODE
}
catch {
    Write-Host "Error: $_" -ForegroundColor Red
    Write-Host "Error details: $($_.ScriptStackTrace)" -ForegroundColor Yellow
    exit 1
}
