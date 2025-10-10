function Invoke-InstallAllUpdates {
    $updates = Get-AvailableUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to install." -ForegroundColor Yellow
        return
    }
    
    $confirmation = Read-Host "Are you sure you want to install all $($updates.Count) available updates? (Y/N)"
    if ($confirmation -eq 'Y' -or $confirmation -eq 'y') {
        Install-SelectedPackages -Packages $updates
    }
}