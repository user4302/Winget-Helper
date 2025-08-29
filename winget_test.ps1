# Simple test to verify winget command execution

# Path to winget
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Check if winget exists
if (-not (Test-Path $wingetPath)) {
    Write-Host "Error: winget not found at $wingetPath" -ForegroundColor Red
    exit 1
}

Write-Host "Found winget at: $wingetPath" -ForegroundColor Green

# Run winget with basic parameters
Write-Host "`nRunning winget upgrade command..." -ForegroundColor Cyan

# Capture output to a file first to handle any encoding issues
$outputFile = ".\winget_output_test.txt"
& $wingetPath upgrade --accept-source-agreements --disable-interactivity --include-unknown | Out-File -FilePath $outputFile -Encoding utf8

# Display the output
Write-Host "`nCommand completed. Output saved to $outputFile" -ForegroundColor Green
Write-Host "`nFirst 20 lines of output:" -ForegroundColor Cyan
Get-Content $outputFile -TotalCount 20 | ForEach-Object { 
    $line = $_.TrimEnd()
    $lineNumber = [array]::IndexOf((Get-Content $outputFile -TotalCount 20), $_) + 1
    Write-Host "[$lineNumber] $line" 
}

# Check if output file was created and has content
if (Test-Path $outputFile -And (Get-Item $outputFile).Length -gt 0) {
    Write-Host "`nTest completed successfully. Output file contains data." -ForegroundColor Green
} else {
    Write-Host "`nWarning: Output file is empty or not created." -ForegroundColor Yellow
}
