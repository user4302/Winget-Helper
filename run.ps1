# This launcher script ensures the application runs in PowerShell 7
# and executes the main script with proper working directory

# Check if running in PowerShell 7 or later
if ($PSVersionTable.PSVersion.Major -lt 7) {
    # Find PowerShell 7 executable
    $ps7Path = if ($IsWindows) {
        # Look for PowerShell 7 in common locations
        $possiblePaths = @(
            "$env:ProgramFiles\PowerShell\7\pwsh.exe",
            "$env:ProgramFiles\PowerShell\7-preview\pwsh.exe",
            "${env:ProgramFiles(x86)}\PowerShell\7\pwsh.exe",
            "${env:ProgramFiles(x86)}\PowerShell\7-preview\pwsh.exe"
        ) | Where-Object { Test-Path $_ } | Select-Object -First 1
        
        if (-not $possiblePaths) {
            Write-Host "Error: PowerShell 7 or later is required but not found." -ForegroundColor Red
            Write-Host "Please install PowerShell 7 from https://aka.ms/powershell-release" -ForegroundColor Yellow
            exit 1
        }
        $possiblePaths
    } else {
        'pwsh'
    }
    
    # Rerun this script in PowerShell 7
    & $ps7Path -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath @args
    exit $LASTEXITCODE
}

# If we get here, we're running in PowerShell 7 or later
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
