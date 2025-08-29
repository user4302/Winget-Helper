# Test script for Winget Upgrade Helper

# Import the script
. .\winget-upgrade-helper.ps1

# Test 1: Check winget availability
Write-Host "`n=== Testing Winget Availability ===" -ForegroundColor Cyan
$isAvailable = Test-WingetAvailable
Write-Host "Winget is available: $isAvailable" -ForegroundColor $(if ($isAvailable) { "Green" } else { "Red" })

# Test 2: Get winget updates
Write-Host "`n=== Testing Get-WingetUpdates ===" -ForegroundColor Cyan
$updates = Get-WingetUpdates -Verbose

if ($null -eq $updates) {
    Write-Host "Failed to get updates. See error above." -ForegroundColor Red
    exit 1
}

# Display results
Write-Host "`n=== Update Results ===" -ForegroundColor Green
Write-Host "Found $($updates.Count) updates"

# Display first 5 updates as a sample
if ($updates.Count -gt 0) {
    Write-Host "`nSample updates (first 5):" -ForegroundColor Yellow
    $updates | Select-Object -First 5 | Format-Table -AutoSize -Property Name, Version, Available, Source
}

# Display update sources summary
$sourceSummary = $updates | Group-Object -Property Source | Select-Object @{Name="Source";Expression={$_.Name}}, Count
Write-Host "`nUpdate Sources:" -ForegroundColor Yellow
$sourceSummary | Format-Table -AutoSize

Write-Host "`nTest completed successfully!" -ForegroundColor Green
