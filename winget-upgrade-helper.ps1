# Winget Upgrade Helper - Simple Version
# Lists available winget upgrades with a basic menu

# Set error action preference
$ErrorActionPreference = 'Stop'

# Winget path and availability check
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Check if winget is available
if (-not (Test-Path $wingetPath)) {
    Write-Host "Error: winget is not installed or not found at $wingetPath" -ForegroundColor Red
    Write-Host "Please install the App Installer from the Microsoft Store: https://www.microsoft.com/store/productId/9NBLGGH4NNS1" -ForegroundColor Yellow
    exit 1
}

# Check if winget is working
try {
    $wingetVersion = & $wingetPath --version 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "Winget command failed"
    }
} catch {
    Write-Host "Error: winget is not working properly. Please make sure it's correctly installed." -ForegroundColor Red
    Write-Host "Try running 'winget --version' in a new PowerShell window to check for issues." -ForegroundColor Yellow
    exit 1
}

# Function to get available updates as objects
function Get-AvailableUpdates {
    # Show loading message
    Write-Host "`n=== Loading available updates... Please wait... ===" -ForegroundColor Yellow
    
    try {
        # First, try with the list command
        Write-Host "Running: winget list --upgrade-available --include-unknown --accept-source-agreements" -ForegroundColor Gray
        $output = & $wingetPath list --upgrade-available --include-unknown --accept-source-agreements 2>&1 | Out-String
        
        # Debug: Show raw output
        Write-Debug "=== Raw Winget Output ==="
        Write-Debug $output
        Write-Debug "=== End Raw Output ==="
        
        # If no output or error, try with the upgrade command as fallback
        if ([string]::IsNullOrWhiteSpace($output) -or $output -match 'No installed package found' -or $output -match 'No updates available') {
            Write-Host "No updates found with 'list' command, trying 'upgrade' command..." -ForegroundColor Yellow
            $output = & $wingetPath upgrade --include-unknown --accept-source-agreements 2>&1 | Out-String
            
            Write-Debug "=== Raw Winget Upgrade Output ==="
            Write-Debug $output
            Write-Debug "=== End Raw Output ==="
        }
        
        # Check if we have any output to parse
        if ([string]::IsNullOrWhiteSpace($output)) {
            Write-Host "No output received from winget commands." -ForegroundColor Yellow
            return @()
        }
        
        $parsed = Parse-WingetTextOutput $output
        Write-Host "Found $($parsed.Count) available updates." -ForegroundColor Green
        return $parsed
        
    } catch {
        Write-Host "Error retrieving updates: $_" -ForegroundColor Red
        if ($output) {
            Write-Host "Command output was: $output" -ForegroundColor Yellow
        }
        return @()
    }
}

# Helper function to parse text output
function Parse-WingetTextOutput {
    param([string]$output)
    
    Write-Debug "=== Parsing winget output ==="
    
    $lines = @()
    $skipRemaining = $false
    
    foreach ($line in ($output -split "`n")) {
        $trimmed = $line.Trim()
        
        # Skip empty lines and progress indicators
        if ([string]::IsNullOrWhiteSpace($trimmed) -or 
            $trimmed -match '^[\\/|\-\s]+$' -or
            $trimmed.StartsWith('---') -or
            $trimmed.StartsWith('Name') -or
            $trimmed.StartsWith('\\') -or
            $trimmed.StartsWith('|') -or
            $trimmed.StartsWith('/')) {
            continue
        }
        
        # Skip messages and set flag to skip remaining lines
        if ($trimmed -match 'up to date|No installed package found|No updates available|package\(s\) have version numbers that cannot be determined|The source requires the current machine|upgrades available|The following packages have an upgrade available, but require explicit targeting for upgrade') {
            $skipRemaining = $true
            continue
        }
        
        # Skip all lines after the explicit targeting message
        if ($skipRemaining) {
            continue
        }
        
        # Only add lines that look like package entries (at least 3 parts when split by whitespace)
        $parts = $trimmed -split '\s+', 4
        if ($parts.Count -ge 3) {
            $lines += $line
        }
    }
    
    $updates = @()
    
    foreach ($line in $lines) {
        $line = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
            continue
        }
        
        # Just store the raw line and add a placeholder for selection
        $updates += [PSCustomObject]@{
            RawLine = $line
            Selected = $false
        }
    }
    
    Write-Debug "Found $($updates.Count) updates"
    return $updates
}

# Function to install specific packages
function Install-SelectedPackages {
    param(
        [Parameter(Mandatory=$true)]
        [array]$Packages
    )
    
    if ($Packages.Count -eq 0) {
        Write-Host "No packages selected for installation." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nThe following packages will be upgraded:" -ForegroundColor Cyan
    foreach ($pkg in $Packages) {
        Write-Host "- $($pkg.RawLine)"
    }
    
    $confirmation = Read-Host "`nProceed with installation? (Y/N)"
    if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
        Write-Host "Installation cancelled." -ForegroundColor Yellow
        return
    }
    
    # Install each selected package using winget upgrade command
    foreach ($pkg in $Packages) {
        Write-Host "`nUpgrading $($pkg.RawLine)..." -ForegroundColor Cyan
        
        try {
            # Extract the package identifier (first word in the line)
            $packageId = ($pkg.RawLine -split '\s+', 2)[0]
            
            # Run winget upgrade with the package identifier
            $process = Start-Process -FilePath $wingetPath -ArgumentList @(
                'upgrade',
                $packageId,
                '--silent',
                '--accept-package-agreements',
                '--accept-source-agreements',
                '--disable-interactivity'
            ) -NoNewWindow -Wait -PassThru
            
            if ($process.ExitCode -eq 0) {
                Write-Host "Successfully upgraded $packageId" -ForegroundColor Green
            } else {
                Write-Host "Failed to upgrade $packageId. Exit code: $($process.ExitCode)" -ForegroundColor Red
            }
        } catch {
            Write-Host "Error upgrading package: $_" -ForegroundColor Red
        }
    }
}

# Function for interactive package selection
function Select-PackagesInteractive {
    param(
        [Parameter(Mandatory=$true)]
        [array]$Packages
    )
    
    $cursorPos = 0
    $selectionMade = $false
    
    # Get console window height to handle paging
    $pageStart = 0
    $selectionMade = $false
    $windowHeight = [Math]::Min(10, [Console]::WindowHeight - 5)
    $originalCursorVisible = [Console]::CursorVisible
    
    try {
        [Console]::CursorVisible = $false
        
        while (-not $selectionMade) {
            # Clear the screen and show header
            Clear-Host
            Write-Host "=== Select Packages to Upgrade ===" -ForegroundColor Cyan
            Write-Host "Use Up/Down/PageUp/PageDown to navigate, Space to select, Enter to confirm, Q to quit"
            Write-Host ("-" * 80) -ForegroundColor DarkGray
            
            # Display packages for current page with checkboxes
            $pageEnd = [Math]::Min($pageStart + $windowHeight, $Packages.Count)
            
            for ($i = $pageStart; $i -lt $pageEnd; $i++) {
                $package = $Packages[$i]
                $prefix = if ($i -eq $cursorPos) { "-> " } else { "   " }
                $selected = if ($package.Selected) { "[X] " } else { "[ ] " }
                
                # Display the raw line as-is
                Write-Host -NoNewline $prefix$selected
                Write-Host $package.RawLine
            }
            
            # Show page info
            $totalPages = [Math]::Ceiling($Packages.Count / $windowHeight)
            $currentPage = [Math]::Floor($pageStart / $windowHeight) + 1
            Write-Host ("-" * 80) -ForegroundColor DarkGray
            Write-Host "Page $currentPage of $totalPages"
            Write-Host "[Space] Toggle  [Enter] Confirm  [Q] Quit"
            
            # Get user input
            $key = $null
            try {
                $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
            } catch {
                # Ignore errors during key read to prevent freezing
                Start-Sleep -Milliseconds 100
                continue
            }
            
            # Process key press
            switch ($key.VirtualKeyCode) {
                38 { # Up arrow
                    $cursorPos = [Math]::Max(0, $cursorPos - 1)
                    # Adjust page if needed
                    if ($cursorPos -lt $pageStart) {
                        $pageStart = [Math]::Max(0, $pageStart - 1)
                    }
                }
                40 { # Down arrow
                    $cursorPos = [Math]::Min($Packages.Count - 1, $cursorPos + 1)
                    # Adjust page if needed
                    if ($cursorPos -ge $pageStart + $windowHeight) {
                        $pageStart = [Math]::Min($Packages.Count - $windowHeight, $pageStart + 1)
                    }
                }
                33 { # Page Up
                    $cursorPos = [Math]::Max(0, $cursorPos - $windowHeight)
                    $pageStart = [Math]::Max(0, $pageStart - $windowHeight)
                }
                34 { # Page Down
                    $cursorPos = [Math]::Min($Packages.Count - 1, $cursorPos + $windowHeight)
                    $pageStart = [Math]::Min($Packages.Count - $windowHeight, $pageStart + $windowHeight)
                }
                32 { # Space - Toggle selection
                    $Packages[$cursorPos].Selected = -not $Packages[$cursorPos].Selected
                }
                13 { # Enter - Confirm selection
                    $selectionMade = $true
                }
                81 { # Q - Quit
                    [Console]::CursorVisible = $originalCursorVisible
                    return $null
                }
            }
        }
        
    }
    finally {
        # Restore cursor visibility
        [Console]::CursorVisible = $originalCursorVisible
    }
    
    $selected = $Packages | Where-Object { $_.Selected }
    if ($selected.Count -eq 0) {
        Write-Host "No packages selected." -ForegroundColor Yellow
        return $null
    }
    
    return $selected
}

# Check if winget is available
if (-not (Test-Path $wingetPath)) {
    Write-Host "Error: Winget not found at $wingetPath" -ForegroundColor Red
    Write-Host "Please install winget first: https://learn.microsoft.com/en-us/windows/package-manager/winget/"
    exit 1
}

# Clear the screen
Clear-Host

# Show main menu
function Show-MainMenu {
    param (
        [string]$Title = 'Winget Upgrade Helper'
    )
    
    Clear-Host
    Write-Host "`n===== $Title =====" -ForegroundColor Cyan
    
    # Updates section
    Write-Host "`n=== Updates ===" -ForegroundColor Green
    Write-Host "1. List available updates"
    Write-Host "2. Install specific updates"
    Write-Host "3. Install all updates"
    
    # Download section
    Write-Host "`n=== Download ===" -ForegroundColor Green
    Write-Host "4. Download pending updates"
    Write-Host "5. Search and download package"
    
    # Management section
    Write-Host "`n=== Management ===" -ForegroundColor Green
    Write-Host "6. Export updates to file"
    Write-Host "7. Import updates from file"
    
    # System section
    Write-Host "`n=== System ===" -ForegroundColor Green
    Write-Host "8. Check winget version"
    Write-Host "9. View logs"
    
    Write-Host "`n0. Quit" -ForegroundColor Red
}

# Helper function to pause and wait for user input
function Pause-ForUser {
    Write-Host "`nPress any key to continue..."
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
}

# Function to get or create download directory
function Get-DownloadDirectory {
    $defaultDir = Join-Path -Path ([Environment]::GetFolderPath('UserProfile')) -ChildPath 'Downloads\winget'
    Write-Host "`nEnter download directory (default: $defaultDir)" -ForegroundColor Cyan
    $userInput = Read-Host "Press Enter to use default or enter a custom path"
    
    $downloadDir = if ([string]::IsNullOrWhiteSpace($userInput)) { 
        $defaultDir 
    } else { 
        $userInput 
    }
    
    # Create directory if it doesn't exist
    if (-not (Test-Path -Path $downloadDir)) {
        try {
            New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null
            Write-Host "Created directory: $downloadDir" -ForegroundColor Green
        } catch {
            Write-Host "Failed to create directory: $_" -ForegroundColor Red
            return $null
        }
    }
    
    return $downloadDir
}

# Function to download offline installers
function Download-OfflineInstallers {
    param (
        [Parameter(Mandatory=$true)]
        [array]$Packages,
        [string]$BaseDownloadDirectory = $null
    )
    
    # Get download directory if not provided
    if ([string]::IsNullOrEmpty($BaseDownloadDirectory)) {
        $BaseDownloadDirectory = Get-DownloadDirectory
        if (-not $BaseDownloadDirectory) {
            Write-Host "Download directory not specified. Operation cancelled." -ForegroundColor Red
            return
        }
    }
    
    # Ensure base directory exists
    if (-not (Test-Path -Path $BaseDownloadDirectory)) {
        try {
            New-Item -ItemType Directory -Path $BaseDownloadDirectory -Force | Out-Null
            Write-Host "Created download directory: $BaseDownloadDirectory" -ForegroundColor Green
        } catch {
            Write-Host "Failed to create download directory: $_" -ForegroundColor Red
            return
        }
    }
    
    $successCount = 0
    $errorCount = 0
    
    foreach ($pkg in $Packages) {
        try {
            # Parse package info from the package object
            if ($pkg -is [string]) {
                # Handle case where package is a raw line from the selection
                $pkgLine = $pkg.Trim()
                if ($pkgLine -match '^\s*\[\s*[xX]?\s*\]\s+([^\s].*?)\s{2,}([^\s]+)\s+([^\s]+)\s+([^\s]+)') {
                    $pkgName = $matches[1].Trim()
                    $pkgId = $matches[2].Trim()
                    $pkgVersion = $matches[4].Trim()  # Using the available version (4th column)
                } else {
                    Write-Host "Skipping invalid package format: $pkgLine" -ForegroundColor Yellow
                    $errorCount++
                    continue
                }
            } else {
                # Handle case where package is an object
                $pkgId = $pkg.Id ?? $pkg.PackageIdentifier
                $pkgVersion = $pkg.Available ?? $pkg.Version
                $pkgName = $pkg.Name ?? $pkg.PackageName
            }
            
            if (-not $pkgId -or -not $pkgVersion) {
                Write-Host "Skipping package with missing ID or version: $pkgName" -ForegroundColor Yellow
                $errorCount++
                continue
            }
            
            # Create package-specific directory
            $pkgDir = Join-Path -Path $BaseDownloadDirectory -ChildPath $pkgId
            
            # Create directory if it doesn't exist
            if (-not (Test-Path -Path $pkgDir)) {
                New-Item -ItemType Directory -Path $pkgDir -Force | Out-Null
                Write-Host "Created package directory: $pkgDir" -ForegroundColor Green
            }
            
            # Check for existing installer files
            $existingFiles = Get-ChildItem -Path $pkgDir -File | 
                Where-Object { $_.Extension -match '\.(exe|msi|msix|appx|msixbundle|appxbundle)$' }
            
            if ($existingFiles.Count -gt 0) {
                Write-Host "Skipping $pkgName - installer already exists in $pkgDir" -ForegroundColor Yellow
                $successCount++
                continue
            }
            
            # Download the package
            Write-Host "`nDownloading $pkgName ($pkgId v$pkgVersion)..." -ForegroundColor Cyan
            
            $wingetArgs = @(
                "download",
                "--id", $pkgId,
                "--version", $pkgVersion,
                "--download-directory", "`"$pkgDir`"",
                "--accept-package-agreements",
                "--accept-source-agreements",
                "--disable-interactivity"
            )
            
            $process = Start-Process -FilePath "winget" -ArgumentList $wingetArgs -NoNewWindow -Wait -PassThru
            
            if ($process.ExitCode -eq 0) {
                Write-Host "Successfully downloaded $pkgName to $pkgDir" -ForegroundColor Green
                $successCount++
            } else {
                Write-Host "Failed to download $pkgName. Exit code: $($process.ExitCode)" -ForegroundColor Red
                $errorCount++
            }
            
        } catch {
            Write-Host "Error downloading package: $_" -ForegroundColor Red
            $errorCount++
            continue
        }
    }
    
    # Show summary
    Write-Host "`nDownload operation completed." -ForegroundColor Cyan
    Write-Host "- Successfully downloaded: $successCount" -ForegroundColor Green
    if ($errorCount -gt 0) {
        Write-Host "- Failed downloads: $errorCount" -ForegroundColor Red
    }
    Write-Host "Files saved to: $BaseDownloadDirectory" -ForegroundColor Cyan
}

# Function to search and download packages
function Search-And-DownloadPackage {
    $searchTerm = Read-Host "`nEnter package name or part of name to search"
    
    if ([string]::IsNullOrWhiteSpace($searchTerm)) {
        Write-Host "Search term cannot be empty." -ForegroundColor Red
        return
    }
    
    Write-Host "`nSearching for '$searchTerm'..." -ForegroundColor Cyan
    
    try {
        $searchResults = & winget search $searchTerm --accept-source-agreements | 
            Select-Object -Skip 3 | 
            Where-Object { $_ -match '^([^\s]+)\s+([^\s]+)\s+([^\s]+)\s+([^\s]+)' } | 
            ForEach-Object {
                if ($_ -match '^([^\s]+)\s+([^\s]+)\s+([^\s]+)\s+([^\s]+)') {
                    [PSCustomObject]@{
                        Name = $matches[1]
                        Id = $matches[2]
                        Version = $matches[3]
                        Source = $matches[4]
                    }
                }
            }
        
        if (-not $searchResults -or $searchResults.Count -eq 0) {
            Write-Host "No packages found matching '$searchTerm'" -ForegroundColor Yellow
            return
        }
        
        # Display search results
        Write-Host "`nSearch Results:" -ForegroundColor Green
        $i = 1
        $searchResults | ForEach-Object {
            Write-Host "$i. $($_.Name) ($($_.Id)) - $($_.Version)" -ForegroundColor Cyan
            $i++
        }
        
        # Let user select a package
        $selection = Read-Host "`nEnter the number of the package to download (or 0 to cancel)"
        
        if ([int]::TryParse($selection, [ref]$null) -and [int]$selection -ge 1 -and [int]$selection -le $searchResults.Count) {
            $selectedPkg = $searchResults[[int]$selection - 1]
            
            # Get the latest version
            $pkgInfo = & winget show --id $selectedPkg.Id --versions | 
                Where-Object { $_ -match '^Version:\s+(.+)' } | 
                Select-Object -First 1
                
            if ($pkgInfo -match '^Version:\s+(.+)') {
                $latestVersion = $matches[1].Trim()
                
                # Create package object with same structure as Get-AvailableUpdates
                $package = [PSCustomObject]@{
                    Name = $selectedPkg.Name
                    Id = $selectedPkg.Id
                    Version = $selectedPkg.Version
                    Available = $latestVersion
                    Source = $selectedPkg.Source
                }
                
                # Download the package
                $downloadDir = Get-DownloadDirectory
                if ($downloadDir) {
                    Download-OfflineInstallers -Packages @($package) -BaseDownloadDirectory $downloadDir
                }
            } else {
                Write-Host "Could not determine latest version for $($selectedPkg.Name)" -ForegroundColor Red
            }
        } else {
            Write-Host "Download cancelled." -ForegroundColor Yellow
        }
        
    } catch {
        Write-Host "Error searching for packages: $_" -ForegroundColor Red
    }
}

# Function to view logs
function View-Logs {
    Write-Host "`n=== View Logs ===" -ForegroundColor Yellow
    $logDir = Join-Path (Get-Location) "logs"
    if (Test-Path $logDir) {
        Get-ChildItem -Path $logDir | Sort-Object LastWriteTime -Descending | Select-Object -First 5 | Format-Table Name, LastWriteTime -AutoSize
        $logFile = Read-Host "`nEnter log file name to view (or press Enter to cancel)"
        if (-not [string]::IsNullOrWhiteSpace($logFile)) {
            $logPath = Join-Path $logDir $logFile
            if (Test-Path $logPath) {
                Get-Content $logPath -Tail 50 | Out-Host -Paging
            } else {
                Write-Host "Log file not found: $logFile" -ForegroundColor Red
            }
        }
    } else {
        Write-Host "No logs directory found." -ForegroundColor Yellow
    }
}

try {
    # Main loop
    do {
        Show-MainMenu
        $selection = Read-Host "`nPlease make a selection (0-9)"
        
        switch ($selection) {
            '1' { # List available updates
                Write-Host "`n=== Checking for updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --disable-interactivity --accept-source-agreements
                Pause-ForUser
            }
            '2' { # Install specific updates
                $updates = Get-AvailableUpdates
                
                if ($updates.Count -eq 0) {
                    Write-Host "No updates available." -ForegroundColor Yellow
                    Pause-ForUser
                    continue
                }
                
                $selectedUpdates = Select-PackagesInteractive -Packages $updates
                
                if ($selectedUpdates) {
                    Install-SelectedPackages -Packages $selectedUpdates
                } else {
                    Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
                }
                Pause-ForUser
            }
            '3' { # Install all updates
                Write-Host "`n=== Installing all updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --all --disable-interactivity --accept-source-agreements
                Pause-ForUser
            }
            '4' { # Download pending updates
                Write-Host "`n=== Download Pending Updates ===" -ForegroundColor Yellow
                $updates = Get-AvailableUpdates
                
                if ($updates.Count -eq 0) {
                    Write-Host "No updates available to download." -ForegroundColor Yellow
                    Pause-ForUser
                    continue
                }
                
                Write-Host "`nAvailable updates:" -ForegroundColor Cyan
                $updates | ForEach-Object { 
                    Write-Host "- $($_.Name) ($($_.Id)) - $($_.Version) -> $($_.Available)" -ForegroundColor White
                }
                
                $selectedUpdates = Select-PackagesInteractive -Packages $updates
                
                if ($selectedUpdates) {
                    $downloadDir = Get-DownloadDirectory
                    if ($downloadDir) {
                        Download-OfflineInstallers -Packages $selectedUpdates -BaseDownloadDirectory $downloadDir
                        Pause-ForUser
                    }
                } else {
                    Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
                    Pause-ForUser
                }
            }
            '5' { # Search and download package
                Search-And-DownloadPackage
                Pause-ForUser
            }
            '6' { # Export updates to file
                Write-Host "`n=== Export updates to file ===" -ForegroundColor Yellow
                $updates = Get-AvailableUpdates
                if ($updates.Count -gt 0) {
                    $exportPath = Read-Host "Enter export file path (leave empty for default)"
                    if ([string]::IsNullOrWhiteSpace($exportPath)) {
                        $exportPath = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "Downloads\winget_updates_$(Get-Date -Format 'yyyyMMdd').txt"
                    }
                    Write-Host "Exporting updates to: $exportPath" -ForegroundColor Green
                    # Add actual export logic here
                } else {
                    Write-Host "No updates available to export." -ForegroundColor Yellow
                }
                Pause-ForUser
            }
            '7' { # Import updates from file
                Write-Host "`n=== Import updates from file ===" -ForegroundColor Yellow
                $importPath = Read-Host "Enter import file path"
                if (Test-Path $importPath) {
                    Write-Host "Importing updates from: $importPath" -ForegroundColor Green
                    # Add actual import logic here
                } else {
                    Write-Host "File not found: $importPath" -ForegroundColor Red
                }
                Pause-ForUser
            }
            '8' { # Check winget version
                Write-Host "`n=== Winget Version ===" -ForegroundColor Yellow
                & $wingetPath --version
                Pause-ForUser
            }
            '9' { # View logs
                View-Logs
                Pause-ForUser
            }
            '0' { break } # Quit
            default {
                Write-Host "Invalid selection, please try again." -ForegroundColor Red
                Start-Sleep -Seconds 1
            }
        }
    } while ($true)
    
    Write-Host "`nThank you for using Winget Upgrade Helper!" -ForegroundColor Green
} catch {
    Write-Host "`nAn error occurred: $_" -ForegroundColor Red
    exit 1
}
