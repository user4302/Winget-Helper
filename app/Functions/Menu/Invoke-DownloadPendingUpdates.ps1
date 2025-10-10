function Invoke-DownloadPendingUpdates {
    Write-Host "`n=== Download Pending Updates ===" -ForegroundColor Yellow
    $updates = Get-AvailableUpdates
    
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to download." -ForegroundColor Yellow
        return
    }
    
    # Check if ConsoleGuiTools is available
    $guiToolsAvailable = Test-ConsoleGuiTools
    
    $selectedUpdates = @()
    
    if ($guiToolsAvailable) {
        # Use ConsoleGuiTools for selection with better formatting
        $selected = $updates | Select-Object @{
            Name = "Package"; 
            Expression = { $_.Name }
        },
        @{
            Name = "ID";
            Expression = { $_.Id }
        },
        @{
            Name = "Current"; 
            Expression = { $_.Version }
        },
        @{
            Name = "Available"; 
            Expression = { $_.Available }
        } |
        Out-ConsoleGridView -Title "Select packages to download (Space to select, Enter to confirm)" -OutputMode Multiple
        
        if ($selected -and $selected.Count -gt 0) {
            # Get the selected packages by ID
            $selectedIds = $selected | ForEach-Object { $_.ID }
            $selectedUpdates = $updates | Where-Object { $_.Id -in $selectedIds }
        }
    } else {
        # Fallback to basic selection
        Write-Host "`nFound $($updates.Count) available updates:" -ForegroundColor Cyan
        $i = 1
        $updates | ForEach-Object {
            Write-Host "$i. $($_.Name) [$($_.Id)] ($($_.Version) -> $($_.Available))" -ForegroundColor Cyan
            $i++
        }
        Write-Host "0. Cancel" -ForegroundColor Yellow

        $selection = Read-Host "`nEnter the numbers of the packages to download (comma-separated) or press Enter to cancel"
        
        if (-not [string]::IsNullOrWhiteSpace($selection)) {
            $indices = $selection -split ',' | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $updates.Count }
            $selectedUpdates = $indices | ForEach-Object { $updates[$_] }
        }
    }
    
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
    } else {
        if (-not $guiToolsAvailable) {
            Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
        }
    }
}