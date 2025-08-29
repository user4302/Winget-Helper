# Test script to capture and analyze winget output

# Path to winget
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Output file
$outputFile = "$PSScriptRoot\winget_output_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"

# Run winget upgrade command
Write-Host "Running winget upgrade command..." -ForegroundColor Cyan
$process = Start-Process -FilePath $wingetPath -ArgumentList @("upgrade", "--disable-interactivity", "--accept-source-agreements") `
    -NoNewWindow -Wait -PassThru -RedirectStandardOutput $outputFile -RedirectStandardError "$outputFile.error"

# Check the exit code
if ($process.ExitCode -eq 0) {
    Write-Host "Winget command completed successfully" -ForegroundColor Green
} else {
    Write-Host "Winget command failed with exit code $($process.ExitCode)" -ForegroundColor Red
}

# Display the output file
if (Test-Path $outputFile) {
    Write-Host "`nOutput from winget command (first 20 lines):" -ForegroundColor Cyan
    Get-Content $outputFile -TotalCount 20 | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
    
    # Show file path
    Write-Host "`nFull output saved to: $outputFile" -ForegroundColor Yellow
} else {
    Write-Host "No output file was created" -ForegroundColor Red
}

# Check for error output
$errorFile = "$outputFile.error"
if (Test-Path $errorFile) {
    Write-Host "`nError output:" -ForegroundColor Red
    Get-Content $errorFile | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
    Write-Host "Error output saved to: $errorFile" -ForegroundColor Yellow
}
