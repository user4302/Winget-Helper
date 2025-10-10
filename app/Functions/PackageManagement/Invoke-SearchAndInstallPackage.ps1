function Invoke-SearchAndInstallPackage {
    [CmdletBinding()]
    param()

    try {
        # Check if winget is available
        if (-not $script:wingetPath) {
            Write-Host "Winget is not installed or not found in PATH. Please install winget and try again." -ForegroundColor Red
            return
        }

        # Get search query from user
        $searchQuery = Read-Host "Enter the package name or part of the name to search for"
        
        if ([string]::IsNullOrWhiteSpace($searchQuery)) {
            Write-Host "No search term provided. Operation cancelled." -ForegroundColor Yellow
            return
        }

        Write-Host "`nSearching for '$searchQuery'..." -ForegroundColor Cyan
        
        # Search for packages using winget
        $searchResult = winget search $searchQuery --accept-source-agreements
        
        if ($LASTEXITCODE -ne 0) {
            Write-Host "Error searching for packages. Please try again." -ForegroundColor Red
            return
        }

        # Check if any results were found
        if ($searchResult.Count -le 3) {  # winget search returns at least 3 lines of header
            Write-Host "No packages found matching '$searchQuery'." -ForegroundColor Yellow
            return
        }

        # Parse the search results
        $packages = $searchResult | Select-Object -Skip 2 | ForEach-Object {
            if ($_ -match '^([^\s]+)\s+([^\s]+)\s+([^\s].*?)\s{2,}([^\s].*?)\s*$') {
                [PSCustomObject]@{
                    Name    = $matches[1].Trim()
                    Id      = $matches[2].Trim()
                    Version = $matches[3].Trim()
                    Source  = $matches[4].Trim()
                }
            }
        } | Where-Object { $_.Name -ne 'Name' -and -not [string]::IsNullOrWhiteSpace($_.Name) }

        if (-not $packages) {
            Write-Host "No valid packages found matching '$searchQuery'." -ForegroundColor Yellow
            return
        }

        # Display packages for selection
        Write-Host "`nFound the following packages:" -ForegroundColor Green
        $i = 1
        $packages | ForEach-Object {
            Write-Host "$i. $($_.Name) [$($_.Id)] ($($_.Version))" -ForegroundColor Cyan
            $i++
        }
        Write-Host "0. Cancel" -ForegroundColor Yellow

        # Get user selection
        $selection = Read-Host "`nEnter the number of the package to install (or 0 to cancel)"
        
        if ($selection -eq '0' -or [string]::IsNullOrWhiteSpace($selection)) {
            Write-Host "Operation cancelled by user." -ForegroundColor Yellow
            return
        }

        $selectedPackage = $packages[$selection - 1]
        if (-not $selectedPackage) {
            Write-Host "Invalid selection. Please try again." -ForegroundColor Red
            return
        }

        # Confirm installation
        Write-Host "`nYou are about to install: $($selectedPackage.Name) ($($selectedPackage.Version))" -ForegroundColor Yellow
        $confirm = Read-Host "Do you want to continue? (Y/N)"
        
        if ($confirm -ne 'Y' -and $confirm -ne 'y') {
            Write-Host "Installation cancelled." -ForegroundColor Yellow
            return
        }

        # Install the package
        Write-Host "`nInstalling $($selectedPackage.Id)..." -ForegroundColor Cyan
        winget install --id $($selectedPackage.Id) --accept-package-agreements --accept-source-agreements
        
        if ($LASTEXITCODE -eq 0) {
            Write-Host "`nSuccessfully installed $($selectedPackage.Name)!" -ForegroundColor Green
        } else {
            Write-Host "`nFailed to install $($selectedPackage.Name). See above for details." -ForegroundColor Red
        }
    }
    catch {
        Write-Host "`nAn error occurred: $_" -ForegroundColor Red
        if ($_.Exception.InnerException) {
            Write-Host "Inner exception: $($_.Exception.InnerException.Message)" -ForegroundColor Red
        }
    }
}
