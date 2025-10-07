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
        # Get updates in text format
        $output = & $wingetPath list --upgrade-available --include-unknown --accept-source-agreements 2>&1
        
        # Check if there was an error
        if ($LASTEXITCODE -ne 0) {
            throw "Winget command failed with exit code $LASTEXITCODE"
        }
        
        return Parse-WingetTextOutput $output
    } catch {
        Write-Host "Error retrieving updates: $_" -ForegroundColor Red
        return @()
    }
}

# Helper function to parse text output
function Parse-WingetTextOutput {
    param([string]$output)
    
    $lines = $output -split "`n" | Where-Object { 
        -not [string]::IsNullOrWhiteSpace($_) -and 
        -not $_.Trim().StartsWith('---') -and
        -not $_.Trim().StartsWith('Name') -and
        -not $_.Contains('up to date') -and
        -not $_.Contains('No installed package found') -and
        -not $_.Contains('No updates available') -and
        -not $_.Contains('package(s) have version numbers that cannot be determined')
    }
    
    $updates = @()
    
    foreach ($line in $lines) {
        $line = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
            continue
        }
        
        # Split on 2 or more spaces to handle the columns
        $parts = $line -split '\s{2,}'
        
        # Skip if we don't have enough parts
        if ($parts.Count -lt 3) { continue }
        
        # The format is: Name Id Version Available Source
        # But the name might contain spaces, so we need to be careful
        
        # The ID is usually the last part before the version
        # Find the first part that looks like a version number
        $versionIndex = -1
        for ($i = 0; $i -lt $parts.Count; $i++) {
            if ($parts[$i] -match '^\d+\.\d+(\.\d+.*)?$') {
                $versionIndex = $i
                break
            }
        }
        
        if ($versionIndex -eq -1) {
            Write-Debug "Could not find version in line: $line"
            continue
        }
        
        $name = ($parts[0..($versionIndex-2)] -join ' ').Trim()
        $id = $parts[$versionIndex-1]
        $version = $parts[$versionIndex]
        $available = $parts[$versionIndex+1]
        $source = if ($parts.Count -gt $versionIndex + 2) { $parts[-1] } else { 'winget' }
        
        # Clean up the available version (remove source if it's included)
        if ($available -eq 'winget') {
            $available = 'Unknown'
            $source = 'winget'
        }
        
        $updates += [PSCustomObject]@{
            Name = $name
            Id = $id
            Version = $version
            Available = $available
            Source = $source
            Selected = $false
        }
    }
    
    return $updates
}

# Function to install specific packages
function Install-SelectedPackages {
    param(
        [Parameter(Mandatory=$true)]
        [array]$Packages
    )
    
    $selectedPackages = $Packages | Where-Object { $_.Selected }
    if ($selectedPackages.Count -eq 0) {
        Write-Host "No packages selected for installation." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nThe following packages will be installed:" -ForegroundColor Cyan
    $selectedPackages | ForEach-Object { 
        Write-Host ("- {0} (Current: {1} -> New: {2})" -f $_.Name, $_.Version, ($_.Available -eq 'Unknown' ? 'latest' : $_.Available))
    }
    
    $confirmation = Read-Host "`nDo you want to proceed with installation? (Y/N)"
    if ($confirmation -notmatch '^[yY]$') {
        Write-Host "Installation cancelled by user." -ForegroundColor Yellow
        return
    }
    
    $successCount = 0
    $failCount = 0
    $failedPackages = @()
    
    foreach ($pkg in $selectedPackages) {
        Write-Host ("`n=== Installing {0} ===" -f $pkg.Name) -ForegroundColor Cyan
        
        # Build the installation command
        $args = @(
            'upgrade'
            '--id', $pkg.Id
            '--disable-interactivity'
            '--accept-source-agreements'
            '--silent'
        )
        
        # Add version if available
        if ($pkg.Available -ne 'Unknown') {
            $args += '--version', $pkg.Available
        }
        
        Write-Host "Running: winget $($args -join ' ')" -ForegroundColor DarkGray
        $process = Start-Process -FilePath $wingetPath -ArgumentList $args -NoNewWindow -Wait -PassThru
        
        if ($process.ExitCode -eq 0) {
            Write-Host "Successfully installed $($pkg.Name)" -ForegroundColor Green
            $successCount++
        } else {
            $errorMsg = "Failed to install $($pkg.Name) (Exit code: $($process.ExitCode))"
            Write-Host $errorMsg -ForegroundColor Red
            $failedPackages += $errorMsg
            $failCount++
        }
    }
    
    # Show summary
    Write-Host "`n=== Installation Summary ===" -ForegroundColor Cyan
    Write-Host "Successfully installed: $successCount" -ForegroundColor Green
    
    if ($failCount -gt 0) {
        Write-Host "Failed to install: $failCount" -ForegroundColor Red
        Write-Host "`nFailed packages:" -ForegroundColor Yellow
        $failedPackages | ForEach-Object { Write-Host "- $_" }
    }
    
    Write-Host "`nPress any key to return to the main menu..."
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
}

# Function to display packages in a formatted table
function Show-PackageList {
    param(
        [Parameter(Mandatory=$true)]
        [array]$Packages
    )
    
    # Calculate column widths
    $nameWidth = ($Packages.Name | Measure-Object -Maximum -Property Length).Maximum + 2
    $idWidth = ($Packages.Id | Measure-Object -Maximum -Property Length).Maximum + 2
    $versionWidth = 15
    $availableWidth = 15
    
    # Ensure minimum widths
    $nameWidth = [Math]::Max($nameWidth, 15)
    $idWidth = [Math]::Max($idWidth, 15)
    
    # Print header
    Write-Host ("{0,-5} {1,-$nameWidth} {2,-$idWidth} {3,-$versionWidth} {4,-$availableWidth}" -f 
        "#", "Name", "ID", "Installed", "Available")
    Write-Host ("{0}" -f ("-" * ($nameWidth + $idWidth + $versionWidth + $availableWidth + 10)))
    
    # Print packages
    for ($i = 0; $i -lt $Packages.Count; $i++) {
        $pkg = $Packages[$i]
        $status = if ($pkg.Selected) { "[X]" } else { "[ ]" }
        Write-Host ("{0,-5} {1,-$nameWidth} {2,-$idWidth} {3,-$versionWidth} {4,-$availableWidth} {5}" -f 
            "$($i + 1).", 
            $pkg.Name.Substring(0, [Math]::Min($pkg.Name.Length, $nameWidth - 3)) + "...",
            $pkg.Id.Substring(0, [Math]::Min($pkg.Id.Length, $idWidth - 3)) + "...",
            $pkg.Version,
            $pkg.Available,
            $status)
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
    $windowHeight = $Host.UI.RawUI.WindowSize.Height - 6  # Leave room for header and prompt
    $pageStart = 0
    
    # Hide cursor during selection
    $originalCursorVisible = [Console]::CursorVisible
    [Console]::CursorVisible = $false
    
    try {
        while (-not $selectionMade) {
            # Calculate visible range
            $pageEnd = [Math]::Min($pageStart + $windowHeight, $Packages.Count)
            
            # Clear console and show header
            [Console]::SetCursorPosition(0, 0)
            Write-Host "=== Select Packages to Upgrade ===" -ForegroundColor Cyan
            Write-Host "Use Up/Down/PageUp/PageDown to navigate, Space to select, Enter to confirm, Q to quit"
            Write-Host ("-" * 80)
            
            # Display visible page of packages
            for ($i = $pageStart; $i -lt $pageEnd; $i++) {
                $pkg = $Packages[$i]
                $prefix = if ($i -eq $cursorPos) { "->" } else { "  " }
                $status = if ($pkg.Selected) { "[X]" } else { "[ ]" }
                $nameDisplay = $pkg.Name
                if ($nameDisplay.Length -gt 35) {
                    $nameDisplay = $nameDisplay.Substring(0, 35) + "..."
                }
                
                # Build the output line
                $line = "$prefix $($status.PadRight(3)) $($nameDisplay.PadRight(40).Substring(0, [Math]::Min(40, $nameDisplay.Length)))"
                $line += " $($pkg.Version.PadRight(15)) $($pkg.Available.PadRight(15))"
                
                # Clear the line before writing to prevent ghosting
                [Console]::Write("`r" + (" " * $Host.UI.RawUI.WindowSize.Width) + "`r")
                Write-Host $line
            }
            
            # Display page info if there are multiple pages
            if ($Packages.Count -gt $windowHeight) {
                $currentPage = [Math]::Floor($cursorPos / $windowHeight) + 1
                $totalPages = [Math]::Ceiling($Packages.Count / $windowHeight)
                Write-Host ("`nPage {0} of {1}" -f $currentPage, $totalPages)
            }
        
            # Get user input
            $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
            
            switch ($key.VirtualKeyCode) {
                38 { # Up arrow
                    $cursorPos = [Math]::Max(0, $cursorPos - 1)
                    if ($cursorPos -lt $pageStart) {
                        $pageStart = [Math]::Max(0, $pageStart - 1)
                    }
                }
                40 { # Down arrow
                    $cursorPos = [Math]::Min($Packages.Count - 1, $cursorPos + 1)
                    if ($cursorPos -ge $pageStart + $windowHeight) {
                        $pageStart = [Math]::Min($Packages.Count - $windowHeight, $pageStart + 1)
                    }
                }
                33 { # Page up
                    $cursorPos = [Math]::Max(0, $cursorPos - $windowHeight)
                    $pageStart = [Math]::Max(0, $pageStart - $windowHeight)
                }
                34 { # Page down
                    $cursorPos = [Math]::Min($Packages.Count - 1, $cursorPos + $windowHeight)
                    $pageStart = [Math]::Min($Packages.Count - $windowHeight, $pageStart + $windowHeight)
                }
                32 { # Space - toggle selection
                    $Packages[$cursorPos].Selected = -not $Packages[$cursorPos].Selected
                }
                13 { # Enter - confirm selection
                    $selectionMade = $true
                }
                81 { # Q - quit
                    return $null
                }
            }
            
            # Adjust page start if cursor is outside current page
            if ($cursorPos -lt $pageStart) {
                $pageStart = $cursorPos
            } elseif ($cursorPos -ge $pageStart + $windowHeight) {
                $pageStart = [Math]::Max(0, $cursorPos - $windowHeight + 1)
            }
        }
    }
    finally {
        # Restore cursor visibility
        [Console]::CursorVisible = $originalCursorVisible
    }
    
    return $Packages | Where-Object { $_.Selected }
}

# Check if winget is available
if (-not (Test-Path $wingetPath)) {
    Write-Host "Error: Winget not found at $wingetPath" -ForegroundColor Red
    Write-Host "Please install winget first: https://learn.microsoft.com/en-us/windows/package-manager/winget/"
    exit 1
}

# Clear the screen
Clear-Host

# Show menu
function Show-Menu {
    param (
        [string]$Title = 'Winget Upgrade Helper'
    )
    
    Write-Host "`n===== $Title =====" -ForegroundColor Cyan
    Write-Host "1. List available updates"
    Write-Host "2. Install specific updates"
    Write-Host "3. Install all updates"
    Write-Host "4. Check winget version"
    Write-Host "Q. Quit"
}

try {
    # Main loop
    do {
        Show-Menu
        $selection = Read-Host "`nPlease make a selection"
        
        switch ($selection) {
            '1' {
                Write-Host "`n=== Checking for updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --disable-interactivity --accept-source-agreements
            }
            '2' {
                $updates = Get-AvailableUpdates
                
                if ($updates.Count -eq 0) {
                    Write-Host "No updates available." -ForegroundColor Yellow
                    continue
                }
                
                # Use interactive selection
                $selectedUpdates = Select-PackagesInteractive -Packages $updates
                
                if ($selectedUpdates) {
                    Install-SelectedPackages -Packages $selectedUpdates
                } else {
                    Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
                }
            }
            '3' {
                Write-Host "`n=== Installing all updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --all --disable-interactivity --accept-source-agreements
            }
            '4' {
                Write-Host "`n=== Winget Version ===" -ForegroundColor Yellow
                & $wingetPath --version
            }
            'q' { break }
            default { 
                Write-Host "Invalid selection, please try again." -ForegroundColor Red 
                continue
            }
        }
        
        if ($selection -ne 'q') {
            Write-Host "`nPress any key to continue..."
            $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
        }
        
    } while ($selection -ne 'q')
    
    Write-Host "`nThank you for using Winget Upgrade Helper!" -ForegroundColor Green
} catch {
    Write-Host "`nAn error occurred: $_" -ForegroundColor Red
    exit 1
}
