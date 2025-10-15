function Invoke-SearchAndInstallPackage {
    [CmdletBinding()]
    param()
    Write-Host "`n=== Search And Install ===" -ForegroundColor Yellow

    try {
        # Check if winget is available
        if (-not $script:wingetPath) {
            Write-Host "Winget is not installed or not found in PATH. Please install winget and try again." -ForegroundColor Red
            return
        }

        # Load ConsoleGuiTools if available
        $guiToolsAvailable = Test-ConsoleGuiTools

        # Get search query from user
        $searchQuery = Read-Host "Enter the package name or part of the name to search for"
        
        if ([string]::IsNullOrWhiteSpace($searchQuery)) {
            Write-Host "No search term provided. Operation cancelled." -ForegroundColor Yellow
            return
        }

        Write-Host "`nSearching for '$searchQuery'..." -ForegroundColor Cyan
        
        # Log the search attempt
        Write-Log "Searching for packages with query: $searchQuery" -Level INFO
        
        try {
            # First try with broad search
            $searchOutput = & $script:wingetPath search $searchQuery `
                --accept-source-agreements `
                --disable-interactivity 2>&1
            
            # If no results, try with wildcards
            if ($searchOutput -match "No package found" -or $searchOutput.Count -le 3) {
                Write-Log "Initial search returned few results, trying with wildcards..." -Level INFO
                $searchOutput = & $script:wingetPath search "*$searchQuery*" `
                    --accept-source-agreements `
                    --disable-interactivity 2>&1
            }
        }
        catch {
            Write-Log "Error during search: $_" -Level ERROR
            $searchOutput = $_.Exception.Message
        }
        
        # Check if the command was successful
        if ($LASTEXITCODE -ne 0) {
            $errorMessage = $searchOutput -join "`n"
            Write-Log "Error searching for packages: $errorMessage" -Level ERROR
            Write-Host "Error searching for packages. Please try again or check the log file for details." -ForegroundColor Red
            Write-Host "Details: $errorMessage" -ForegroundColor DarkGray
            return
        }
        
        # Convert the output to an array of lines and filter out empty lines
        $lines = $searchOutput -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
        
        # Initialize array to hold package objects
        $packages = @()
        $headerSkipped = $false
        $currentPackage = $null
        
        # Process each line
        foreach ($line in $lines) {
            $line = $line.Trim()
            
            # Skip empty lines and separator lines
            if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
                continue
            }
            
            # Detect and skip the header line that contains column names
            if (-not $headerSkipped -and $line -match '^Name\s+Id\s+Version\s+') {
                $headerSkipped = $true
                continue
            }
            
            # Only process lines after the header
            if (-not $headerSkipped) {
                continue
            }
            
            # Handle the case where the line might be wrapped
            if ($line -match '^\s' -and $packages.Count -gt 0) {
                # This is likely a continuation of the previous line
                $packages[-1].Name += ' ' + $line.Trim()
                continue
            }
            
            # Split the line into columns, handling multiple spaces
            $columns = $line -split '\s{2,}' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
            
            # Ensure we have at least 4 columns (Name, ID, Version, Source)
            if ($columns.Count -ge 4) {
                $package = [PSCustomObject]@{
                    Name    = $columns[0].Trim()
                    Id      = $columns[1].Trim()
                    Version = $columns[2].Trim()
                    Source  = $columns[3].Trim()
                }
                
                # Only add if not a duplicate
                if (-not ($packages | Where-Object { $_.Id -eq $package.Id })) {
                    $packages += $package
                    Write-Log "Found package: $($package.Name) ($($package.Id)) $($package.Version) [$($package.Source)]" -Level DEBUG
                }
            }
        }
        
        # Check if we found any packages
        if ($packages.Count -eq 0) {
            $message = "No packages found matching '$searchQuery'. Try a broader search term."
            Write-Log $message -Level INFO
            Write-Host $message -ForegroundColor Yellow
            return
        }
        
        $totalPackages = $packages.Count
        if ($totalPackages -eq 0) {
            Write-Host "`nNo packages found matching '$searchQuery'" -ForegroundColor Yellow
            Write-Host "Try using a different search term or check the spelling." -ForegroundColor Gray
            return
        }
        
        Write-Log "Found $totalPackages packages matching '$searchQuery'" -Level INFO
        Write-Host "`nFound $totalPackages packages:" -ForegroundColor Green

        # Display search results and get user selection
        $selectedPackage = $null
        if ($guiToolsAvailable) {
            # Use ConsoleGuiTools for selection with better formatting
            $selected = $packages | Select-Object @{
                Name = "Package"; 
                Expression = { $_.Name }
            },
            @{
                Name = "ID";
                Expression = { $_.Id }
            },
            @{
                Name = "Version"; 
                Expression = { $_.Version }
            },
            @{
                Name = "Source"; 
                Expression = { $_.Source }
            } |
            Out-ConsoleGridView -Title "Select a package to install (Enter to select, Esc to cancel)" -OutputMode Single
            
            if ($selected) {
                # Get the selected package by ID
                $selectedPackage = $packages | Where-Object { $_.Id -eq $selected.ID } | Select-Object -First 1
            }
        }
        else {
            # Fallback to basic selection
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
        }

        if (-not $selectedPackage) {
            Write-Host "Operation cancelled by user." -ForegroundColor Yellow
            return
        }

        # Show installation details and get confirmation
        Write-Host "`n=== Package Installation ===" -ForegroundColor Cyan
        Write-Host "Package: $($selectedPackage.Name)" -ForegroundColor White
        Write-Host "Version: $($selectedPackage.Version)" -ForegroundColor White
        Write-Host "ID: $($selectedPackage.Id)" -ForegroundColor White
        Write-Host "Source: $($selectedPackage.Source)" -ForegroundColor White
        
        $response = Read-Host "`nDo you want to install this package? (Y/N)"
        $confirm = ($response -eq 'Y' -or $response -eq 'y')

        if ($confirm) {
            # Install the package
            Write-Host "`nInstalling $($selectedPackage.Id)..." -ForegroundColor Cyan
            & $script:wingetPath install --id $($selectedPackage.Id) --accept-package-agreements --accept-source-agreements
            
            if ($LASTEXITCODE -eq 0) {
                Write-Host "`nSuccessfully installed $($selectedPackage.Name)!" -ForegroundColor Green
            }
            else {
                Write-Host "`nFailed to install $($selectedPackage.Name). See above for details." -ForegroundColor Red
            }
        } else {
            Write-Host "Installation cancelled by user." -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "`nAn error occurred: $_" -ForegroundColor Red
        if ($_.Exception.InnerException) {
            Write-Host "Inner exception: $($_.Exception.InnerException.Message)" -ForegroundColor Red
        }
    }
}
