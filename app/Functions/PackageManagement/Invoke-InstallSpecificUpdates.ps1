function Invoke-InstallSpecificUpdates {
    [CmdletBinding()]
    param()
    Write-Host "`n=== Install Specific Updates ===" -ForegroundColor Yellow
    
    # Load ConsoleGuiTools if available
    $guiToolsAvailable = Test-ConsoleGuiTools
    
    $updates = Get-AvailableUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to install." -ForegroundColor Yellow
        return
    }
    
    if ($guiToolsAvailable) {
        # Use ConsoleGuiTools for selection with separate version columns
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
            Expression = { 
                if ([string]::IsNullOrEmpty($_.Version)) { "Not installed" } 
                else { $_.Version }
            }
        },
        @{
            Name = "New"; 
            Expression = { $_.Available }
        } |
        Out-ConsoleGridView -Title "Select packages to install (Space to select, Enter to confirm)" -OutputMode Multiple
        
        if ($selected -and $selected.Count -gt 0) {
            $packagesToInstall = @()
            # Get the selected packages by ID
            foreach ($item in $selected) {
                $packageId = $item.ID
                $package = $updates | Where-Object { $_.Id -eq $packageId }
                if ($package) {
                    $packagesToInstall += $package
                }
            }
            
            if ($packagesToInstall.Count -gt 0) {
                Install-SelectedPackages -Packages $packagesToInstall
            }
        }
    }
    else {
        # Fallback to basic selection
        Write-Host "`nAvailable Updates:" -ForegroundColor Cyan
        for ($i = 0; $i -lt $updates.Count; $i++) {
            Write-Host "$($i + 1). $($updates[$i].Name) ($($updates[$i].Version) -> $($updates[$i].Available))"
        }
        
        $selection = Read-Host "`nEnter the numbers of the packages to install (comma-separated) or press Enter to cancel"
        if ([string]::IsNullOrWhiteSpace($selection)) {
            Write-Host "Operation cancelled." -ForegroundColor Yellow
            return
        }
        
        $indices = $selection -split ',' | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $updates.Count }
        $selectedUpdates = $indices | ForEach-Object { $updates[$_] }
        
        if ($selectedUpdates) {
            Install-SelectedPackages -Packages $selectedUpdates
        }
        else {
            Write-Host "No valid packages selected." -ForegroundColor Red
        }
    }
}