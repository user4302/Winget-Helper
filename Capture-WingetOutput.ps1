# Run winget and capture raw output
$output = & "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe" list --upgrade-available --accept-source-agreements 2>&1

# Save to file
$output | Out-File -FilePath "$PSScriptRoot\winget_raw_output.txt" -Force
Write-Host "Raw output saved to: $PSScriptRoot\winget_raw_output.txt" -ForegroundColor Green

# Display first 20 lines of output
Write-Host "`n=== First 20 lines of output ===" -ForegroundColor Cyan
$output | Select-Object -First 20 | ForEach-Object { Write-Host $_ }
