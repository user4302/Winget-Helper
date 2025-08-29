# Test script for List-WingetUpdates function
. .\winget_upgrade_helper.ps1

# Test the List-WingetUpdates function
$updates = List-WingetUpdates

# Display the results
if ($updates) {
    Write-Host "`nFound $($updates.Count) updates:" -ForegroundColor Green
    $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source
} else {
    Write-Host "No updates found or an error occurred." -ForegroundColor Yellow
}

# Save updates to a file for inspection
$updates | ConvertTo-Json -Depth 3 | Out-File -FilePath ".\test_updates.json" -Encoding utf8
Write-Host "`nUpdate details saved to test_updates.json" -ForegroundColor Cyan
