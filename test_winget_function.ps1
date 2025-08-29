# Simple test script for List-WingetUpdates function

# Import the main script
. .\winget_upgrade_helper.ps1

# Enable debug logging
$script:DebugPreference = "Continue"

# Test the List-WingetUpdates function
Write-Host "Testing List-WingetUpdates function..." -ForegroundColor Cyan

# Call the function
$updates = List-WingetUpdates -Verbose

# Display the results
if ($updates -and $updates.Count -gt 0) {
    Write-Host "`nFound $($updates.Count) updates:" -ForegroundColor Green
    $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source -Wrap
    
    # Save to file for inspection
    $updates | ConvertTo-Json -Depth 3 | Out-File -FilePath ".\found_updates.json" -Encoding utf8
    Write-Host "`nParsed updates saved to found_updates.json" -ForegroundColor Cyan
} else {
    Write-Host "No updates found or an error occurred." -ForegroundColor Yellow
}

# Display the last 20 lines of the debug log
if (Test-Path ".\debug.log") {
    Write-Host "`nLast 20 lines of debug log:" -ForegroundColor Cyan
    Get-Content ".\debug.log" -Tail 20 | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
}
