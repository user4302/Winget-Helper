# Test script for List-WingetUpdates function
. .\winget_upgrade_helper.ps1

# Enable debug logging
$script:DebugPreference = "Continue"

# Test the List-WingetUpdates function
Write-Host "Testing List-WingetUpdates function..." -ForegroundColor Cyan
$updates = List-WingetUpdates

# Display the results
if ($updates) {
    Write-Host "`nFound $($updates.Count) updates:" -ForegroundColor Green
    $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source
    
    # Save to file for inspection
    $updates | ConvertTo-Json -Depth 3 | Out-File -FilePath ".\test_parsed_updates.json" -Encoding utf8
    Write-Host "`nParsed updates saved to test_parsed_updates.json" -ForegroundColor Cyan
} else {
    Write-Host "No updates found or an error occurred." -ForegroundColor Yellow
}
