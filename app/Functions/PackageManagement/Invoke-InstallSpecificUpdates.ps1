function Invoke-InstallSpecificUpdates {
    $updates = Get-AvailableUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to install." -ForegroundColor Yellow
        return
    }
    
    $selected = $updates | Out-GridView -Title "Select packages to install" -PassThru
    if ($selected -and $selected.Count -gt 0) {
        Install-SelectedPackages -Packages $selected
    }
}