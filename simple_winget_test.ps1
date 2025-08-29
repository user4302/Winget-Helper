# Simple test to verify winget command output

# Path to winget
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Create a timestamp for the output file
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$outputFile = "$PSScriptRoot\winget_output_${timestamp}.txt"

# Run winget with --disable-interactivity and --accept-source-agreements
Write-Host "Running winget command..." -ForegroundColor Cyan
& $wingetPath upgrade --disable-interactivity --accept-source-agreements --include-unknown | Out-File -FilePath $outputFile -Encoding utf8

# Display the output file location
Write-Host "Output saved to: $outputFile" -ForegroundColor Green

# Display the first 20 lines of the output
Write-Host "`nFirst 20 lines of output:" -ForegroundColor Cyan
Get-Content -Path $outputFile -TotalCount 20 | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }

# Display the last 20 lines of the output
Write-Host "`nLast 20 lines of output:" -ForegroundColor Cyan
Get-Content -Path $outputFile -Tail 20 | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
