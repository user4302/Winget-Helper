# Check if winget is available and working

# Path to winget
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Check if winget exists
if (-not (Test-Path $wingetPath)) {
    Write-Host "Winget not found at $wingetPath" -ForegroundColor Red
    exit 1
}

Write-Host "Found winget at: $wingetPath" -ForegroundColor Green

# Get winget version
$version = & $wingetPath --version 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "Winget version: $version" -ForegroundColor Green
} else {
    Write-Host "Failed to get winget version: $version" -ForegroundColor Red
    exit 1
}

# Run winget upgrade command with output to a file
$outputFile = "$env:TEMP\winget_upgrade_output.txt"
Write-Host "Running winget upgrade command..." -ForegroundColor Cyan

# Run the command with Start-Process to capture output
$process = Start-Process -FilePath $wingetPath -ArgumentList @("upgrade", "--disable-interactivity", "--accept-source-agreements", "--include-unknown") `
    -NoNewWindow -Wait -PassThru -RedirectStandardOutput $outputFile -RedirectStandardError "$outputFile.error"

# Check the exit code
if ($process.ExitCode -eq 0) {
    Write-Host "Winget command completed successfully" -ForegroundColor Green
} else {
    Write-Host "Winget command failed with exit code $($process.ExitCode)" -ForegroundColor Red
}

# Display the output file
if (Test-Path $outputFile) {
    Write-Host "`nOutput from winget command:" -ForegroundColor Cyan
    Get-Content $outputFile | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
} else {
    Write-Host "No output file was created" -ForegroundColor Yellow
}

# Check for error output
$errorFile = "$outputFile.error"
if (Test-Path $errorFile) {
    Write-Host "`nError output:" -ForegroundColor Red
    Get-Content $errorFile | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
}

Write-Host "`nTest completed" -ForegroundColor Cyan
