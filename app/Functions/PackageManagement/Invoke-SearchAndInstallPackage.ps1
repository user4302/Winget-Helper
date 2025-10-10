function Invoke-SearchAndInstallPackage {
    [CmdletBinding()]
    param()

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
        
        # Try to get results in JSON format first
        $packages = @()
        $searchOutput = & $script:wingetPath search $searchQuery --accept-source-agreements 2>$null
        
        if ($searchOutput -and $searchOutput[0] -eq '[') {
            $packages = $searchOutput | ConvertFrom-Json | ForEach-Object {
                [PSCustomObject]@{
                    Name    = $_.Name
                    Id      = $_.Id
                    Version = $_.Version
                    Source  = $_.Source
                }
            }
        } else {
            # Fallback to text parsing if JSON output is not available
            $searchOutput = & $script:wingetPath search $searchQuery --accept-source-agreements 2>&1 | Out-String
            if ($LASTEXITCODE -ne 0) {
                Write-Host "Error searching for packages. Please try again." -ForegroundColor Red
                return
            }
            
            $lines = $searchOutput -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
            
            # Skip the header lines (first 3 lines)
            for ($i = 3; $i -lt $lines.Count; $i++) {
                $line = $lines[$i].Trim()
                
                if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
                    continue
                }
                
                # Split the line into columns, handling quoted fields and multiple spaces
                $columns = $line -split '\s{2,}' | Where-Object { $_ -ne '' }
                
                if ($columns.Count -ge 4) {
                    $packages += [PSCustomObject]@{
                        Name    = $columns[0].Trim()
                        Id      = $columns[1].Trim()
                        Version = $columns[2].Trim()
                        Source  = $columns[3].Trim()
                    }
                }
            }
        }
        
        if (-not $packages -or $packages.Count -eq 0) {
            Write-Host "No packages found matching '$searchQuery'." -ForegroundColor Yellow
            return
        }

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

        # Confirm installation with version information
        $confirmationMessage = "You are about to install:`n" +
                             "Package: $($selectedPackage.Name)`n" +
                             "Version: $($selectedPackage.Version)`n" +
                             "ID: $($selectedPackage.Id)`n" +
                             "Source: $($selectedPackage.Source)`n`n" +
                             "Do you want to continue?"

        # Show confirmation dialog
        $confirm = $true
        if ($guiToolsAvailable) {
            $confirm = [PSCustomObject]@{
                Action = "Install"
                Package = $selectedPackage.Name
                Version = $selectedPackage.Version
                ID = $selectedPackage.Id
            } | Out-ConsoleGridView -Title $confirmationMessage -OutputMode Single
        } else {
            Write-Host "`n$confirmationMessage" -ForegroundColor Yellow
            $response = Read-Host "(Y/N)"
            $confirm = ($response -eq 'Y' -or $response -eq 'y')
        }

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
