function Invoke-DownloadPendingUpdates {
    Write-Host "`n=== Download Pending Updates ===" -ForegroundColor Yellow
    $updates = Get-AvailableUpdates
    
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to download." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nFound $($updates.Count) available updates:" -ForegroundColor Cyan
    foreach ($_ in $updates) {
        Write-Host "- $($_.Name) ($($_.Id)) - $($_.Version) -> $($_.Available)" -ForegroundColor White
    }
    
    $selectedUpdates = $updates | Out-GridView -Title "Select packages to download" -PassThru
    
    if ($selectedUpdates -and $selectedUpdates.Count -gt 0) {
        $downloadDir = Get-DownloadDirectory
        if ($downloadDir) {
            $upgradesList = $selectedUpdates | ForEach-Object {
                [PSCustomObject]@{
                    Id        = $_.Id.Trim()
                    Name      = $_.Name.Trim()
                    Version   = $_.Version.Trim()
                    Available = $_.Available.Trim()
                    Source    = $_.Source.Trim()
                    Selected  = $false
                }
            }
            
            if ($upgradesList.Count -gt 0) {
                Download-OfflineInstallers -Packages $upgradesList -BaseDownloadDirectory $downloadDir
            } else {
                Write-Host "No valid packages selected for download." -ForegroundColor Yellow
            }
        }
    }
    else {
        Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
    }
}