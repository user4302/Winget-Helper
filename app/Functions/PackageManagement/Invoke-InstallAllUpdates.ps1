function Invoke-InstallAllUpdates {
    Write-Host "`n=== Install All Updates ===" -ForegroundColor Yellow
    $updates = Get-AvailableUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to install." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nThe following packages will be installed/upgraded:" -ForegroundColor Cyan
    $updates | Select-Object Name, Id, Version, Available | Format-Table -AutoSize
    
    $confirmation = Read-Host "`nAre you sure you want to install all $($updates.Count) available updates? (Y/N)"
    if ($confirmation -eq 'Y' -or $confirmation -eq 'y') {
        Install-SelectedPackages -Packages $updates
    } else {
        Write-Host "Operation cancelled by user." -ForegroundColor Yellow
    }
}