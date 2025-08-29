# Test script for winget_upgrade_helper.ps1

# Import the main script
. .\winget_upgrade_helper.ps1

# Enable debug logging
$script:DebugPreference = "Continue"

# Test the List-WingetUpdates function
Write-Host "Testing List-WingetUpdates function..." -ForegroundColor Cyan

# Call the function with verbose output
$updates = List-WingetUpdates -Verbose

# Display the results
if ($updates -and $updates.Count -gt 0) {
    Write-Host "`nFound $($updates.Count) updates:" -ForegroundColor Green
    $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source -Wrap
    
    # Save to file for inspection
    $updates | ConvertTo-Json -Depth 3 | Out-File -FilePath ".\test_updates.json" -Encoding utf8
    Write-Host "`nParsed updates saved to test_updates.json" -ForegroundColor Cyan
    
    # Save as CSV for better readability
    $updates | Export-Csv -Path ".\test_updates.csv" -NoTypeInformation -Encoding UTF8
    Write-Host "Parsed updates also saved to test_updates.csv" -ForegroundColor Cyan
} else {
    Write-Host "No updates found or an error occurred." -ForegroundColor Yellow
}

# Display any errors from the log
if (Test-Path ".\debug.log") {
    Write-Host "`nDebug log content:" -ForegroundColor Cyan
    Get-Content ".\debug.log" -Tail 20 | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
}
