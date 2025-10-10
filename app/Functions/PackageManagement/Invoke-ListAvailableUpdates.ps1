function Invoke-ListAvailableUpdates {
    Write-Host "`n=== List Available Updates ===" -ForegroundColor Yellow
    $updates = Get-AvailableUpdates
    
    if ($updates) {
        $updates | Select-Object Name, Id, Version, Available | Format-Table -AutoSize
        Write-Host "`nFound $($updates.Count) available updates." -ForegroundColor Green
    } else {
        Write-Host "No updates available." -ForegroundColor Yellow
    }
}