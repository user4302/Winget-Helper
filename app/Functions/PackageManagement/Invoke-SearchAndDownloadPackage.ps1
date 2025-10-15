function Invoke-SearchAndDownloadPackage {
    [CmdletBinding()]
    param()
    Write-Host "`n=== Search And Download ===" -ForegroundColor Yellow
    
    # Check if winget is available
    if (-not $script:wingetPath) {
        Write-Host "Winget is not installed or not found in PATH. Please install winget and try again." -ForegroundColor Red
        return
    }
    
    # Load ConsoleGuiTools if available
    $guiToolsAvailable = Test-ConsoleGuiTools
    
    # Get search query from user
    $searchTerm = Read-Host "`nEnter package name or part of name to search"
    
    if ([string]::IsNullOrWhiteSpace($searchTerm)) {
        Write-Host "Search term cannot be empty." -ForegroundColor Red
        return
    }
    
    Write-Host "`nSearching for '$searchTerm'..." -ForegroundColor Cyan
    
    try {
        # Try to get results in JSON format first
        $packages = @()
        $searchOutput = & $script:wingetPath search $searchTerm --accept-source-agreements 2>$null
        
        if ($searchOutput -and $searchOutput[0] -eq '[') {
            $searchOutput | ConvertFrom-Json | ForEach-Object {
                $packages += [PSCustomObject]@{
                    Name    = $_.Name
                    Id      = $_.Id
                    Version = $_.Version
                    Source  = $_.Source
                }
            }
        } else {
            # Fallback to text parsing if JSON output is not available
            $searchOutput = & $script:wingetPath search $searchTerm --accept-source-agreements 2>&1 | Out-String
            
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
        
        if ($packages.Count -eq 0) {
            Write-Host "No packages found matching '$searchTerm'" -ForegroundColor Yellow
            return
        }
        
        # Let user select packages to download
        $selectedPackages = @()
        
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
            } |
            Out-ConsoleGridView -Title "Select packages to download (Space to select, Enter to confirm)" -OutputMode Multiple
            
            if ($selected -and $selected.Count -gt 0) {
                # Get the selected packages directly from the selection
                $selectedPackages = $selected | ForEach-Object {
                    [PSCustomObject]@{
                        Name    = $_.Package
                        Id      = $_.ID
                        Version = $_.Version
                        Source  = $packages | Where-Object { $_.Id -eq $_.ID } | Select-Object -ExpandProperty Source -First 1
                    }
                }
            }
        } else {
            # Fallback to basic selection
            Write-Host "`nFound the following packages:" -ForegroundColor Green
            $i = 1
            $packages | ForEach-Object {
                Write-Host "$i. $($_.Name) [$($_.Id)] ($($_.Version))" -ForegroundColor Cyan
                $i++
            }
            Write-Host "0. Cancel" -ForegroundColor Yellow

            # Get user selection
            $selection = Read-Host "`nEnter the numbers of the packages to download (comma-separated) or press Enter to cancel"
            
            if ([string]::IsNullOrWhiteSpace($selection)) {
                Write-Host "Download cancelled." -ForegroundColor Yellow
                return
            }
            
            $indices = $selection -split ',' | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $packages.Count }
            $selectedPackages = $indices | ForEach-Object { $packages[$_] }
        }
        
        if ($selectedPackages.Count -eq 0) {
            Write-Host "No packages selected. Operation cancelled." -ForegroundColor Yellow
            return
        }
        
        # Show confirmation with package details
        $confirmationMessage = "You are about to download the following packages:`n"
        $selectedPackages | ForEach-Object {
            $confirmationMessage += "- $($_.Name) ($($_.Version)) [$($_.Id)]`n"
        }
        $confirmationMessage += "`nDo you want to continue?"
        
        $confirm = $true
        if ($guiToolsAvailable) {
            $confirm = [PSCustomObject]@{
                Action = "Download"
                Packages = $selectedPackages.Count
                TotalSize = "Varies"
            } | Out-ConsoleGridView -Title $confirmationMessage -OutputMode Single
        } else {
            Write-Host "`n$confirmationMessage" -ForegroundColor Yellow
            $response = Read-Host "(Y/N)"
            $confirm = ($response -eq 'Y' -or $response -eq 'y')
        }
        
        if (-not $confirm) {
            Write-Host "Download cancelled by user." -ForegroundColor Yellow
            return
        }
        
        # Get download directory
        $downloadDir = Get-DownloadDirectory
        
        # Download each selected package
        $downloadSuccess = $true
        foreach ($package in $selectedPackages) {
            Write-Host "`nDownloading $($package.Name) ($($package.Version))..." -ForegroundColor Cyan
            
            # Create a temporary directory for this package
            $tempDir = Join-Path $env:TEMP "winget-download-$([System.Guid]::NewGuid().ToString())"
            New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
            
            try {
                # Download the package
                & $script:wingetPath download --id $($package.Id) --version $($package.Version) --download-directory $tempDir --accept-package-agreements --accept-source-agreements
                
                if ($LASTEXITCODE -eq 0) {
                    # Get the downloaded files
                    $downloadedFiles = Get-ChildItem -Path $tempDir -Recurse -File | 
                        Where-Object { $_.Extension -match '\.(msix|msixbundle|appx|appxbundle|msi|exe|zip)$' }
                    
                    if ($downloadedFiles.Count -gt 0) {
                        # Create a directory for this package in the download folder
                        $packageDir = Join-Path $downloadDir "$($package.Name) - $($package.Version)"
                        New-Item -ItemType Directory -Path $packageDir -Force | Out-Null
                        
                        # Move the downloaded files to the package directory
                        $downloadedFiles | ForEach-Object {
                            $destPath = Join-Path $packageDir $_.Name
                            Move-Item -Path $_.FullName -Destination $destPath -Force
                            Write-Host "  ✓ $($_.Name) downloaded to $destPath" -ForegroundColor Green
                        }
                    } else {
                        Write-Host "  ! No installer files found in the downloaded package." -ForegroundColor Yellow
                        $downloadSuccess = $false
                    }
                } else {
                    Write-Host "  ! Failed to download $($package.Name). See above for details." -ForegroundColor Red
                    $downloadSuccess = $false
                }
            }
            catch {
                Write-Host "  ! Error downloading $($package.Name): $_" -ForegroundColor Red
                $downloadSuccess = $false
            }
            finally {
                # Clean up the temporary directory
                if (Test-Path $tempDir) {
                    Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
                }
            }
        }
        
        if ($downloadSuccess) {
            Write-Host "`nAll downloads completed successfully!" -ForegroundColor Green
        } else {
            Write-Host "`nSome downloads may have failed. Please check the messages above for details." -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "`nAn error occurred: $_" -ForegroundColor Red
        if ($_.Exception.InnerException) {
            Write-Host "Inner exception: $($_.Exception.InnerException.Message)" -ForegroundColor Red
        }
    }
}