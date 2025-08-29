# Simple winget upgrade lister

# Path to winget
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Output file
$outputFile = ".\winget_simple_output.txt"

# Run winget and capture output
Write-Host "Running winget upgrade..." -ForegroundColor Cyan
Start-Process -FilePath $wingetPath -ArgumentList @("upgrade", "--accept-source-agreements", "--disable-interactivity", "--include-unknown") `
    -NoNewWindow -Wait -RedirectStandardOutput $outputFile

# Display the output
if (Test-Path $outputFile) {
    Write-Host "=== Winget Output ===" -ForegroundColor Green
    Get-Content $outputFile | ForEach-Object { Write-Host $_ }
    Write-Host "====================" -ForegroundColor Green
    Write-Host "Output saved to $outputFile" -ForegroundColor Cyan
} else {
    Write-Host "Error: Failed to capture winget output" -ForegroundColor Red
}
