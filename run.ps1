# This launcher script handles the execution policy and runs the main script
# Save this as run.ps1 and run it instead of main.ps1 directly

# Set execution policy for this process only
$ErrorActionPreference = 'Stop'

try {
    # Run the main script with bypassed execution policy
    & powershell -ExecutionPolicy Bypass -File "$PSScriptRoot\app\main.ps1" @args
    exit $LASTEXITCODE
}
catch {
    Write-Host "Error: $_" -ForegroundColor Red
    exit 1
}
