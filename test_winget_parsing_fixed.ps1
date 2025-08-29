# Test script for List-WingetUpdates function

# Import the main script
. "$PSScriptRoot\winget_upgrade_helper.ps1"

# Enable verbose output
$VerbosePreference = "Continue"

# Call the function to list updates
Write-Host "Testing List-WingetUpdates function..." -ForegroundColor Cyan
$updates = List-WingetUpdates -Verbose

# Display the results
if ($updates -and $updates.Count -gt 0) {
    Write-Host "`nFound $($updates.Count) updates:" -ForegroundColor Green
    $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source
    
    # Save results to files for inspection
    $updates | ConvertTo-Json -Depth 3 | Out-File -FilePath "$PSScriptRoot\parsed_updates.json" -Encoding utf8
    $updates | Export-Csv -Path "$PSScriptRoot\parsed_updates.csv" -NoTypeInformation -Encoding UTF8
    
    Write-Host "`nResults saved to parsed_updates.json and parsed_updates.csv" -ForegroundColor Cyan
} else {
    Write-Host "No updates found or an error occurred." -ForegroundColor Yellow
}

# Display the last 20 lines of the debug log
$logFile = Get-ChildItem -Path "$PSScriptRoot\logs" -Filter "*.log" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($logFile) {
    Write-Host "`nLast 20 lines of debug log:" -ForegroundColor Cyan
    Get-Content -Path $logFile.FullName -Tail 20 | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
} else {
    Write-Host "No debug log file found." -ForegroundColor Yellow
}
