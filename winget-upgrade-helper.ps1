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
    
    $lines = $output -split "`n" | Where-Object { 
        $line = $_.Trim()
        -not [string]::IsNullOrWhiteSpace($line) -and 
        -not $line.StartsWith('---') -and
        -not $line.StartsWith('Name') -and
        -not $line.StartsWith('\') -and
        -not $line.StartsWith('|') -and
        -not $line.Contains('up to date') -and
        -not $line.Contains('No installed package found') -and
        -not $line.Contains('No updates available') -and
        -not $line.Contains('package(s) have version numbers that cannot be determined') -and
        -not $line.Contains('The source requires the current machine') -and
        -not $line.Contains('upgrades available') -and
        -not $line.Contains('The following packages have an upgrade available, but require explicit targeting for upgrade:')
    }
    
    $updates = @()
    
    # Process each line and extract package info if it matches the expected format
    foreach ($line in $lines) {
        $line = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
            continue
        }
        
        # Skip lines that don't look like package entries
        if (-not ($line -match '^[^\s]+(\s+[^\s]+){2,}')) {
            Write-Debug "Skipping non-package line: $line"
            continue
        }
        
        # Clean up the line by normalizing whitespace
        $cleanLine = $line -replace '\s+', ' ' -replace '^\s+|\s+$', ''
        
        $updates += [PSCustomObject]@{
            RawLine = $cleanLine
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
                
                # Display the line with proper alignment
                $displayLine = $package.RawLine
                
                # If the line looks like a package entry, align the columns
                if ($displayLine -match '^([^\s]+(\s+[^\s]+){2,})$') {
                    # Split into columns and re-join with consistent spacing
                    $parts = $displayLine -split '\s+', 5
                    if ($parts.Count -ge 4) {
                        $name = $parts[0]
                        $id = $parts[1]
                        $version = $parts[2]
                        $available = $parts[3]
                        $source = if ($parts.Count -gt 4) { $parts[4] } else { '' }
                        
                        $displayLine = "{0,-40} {1,-30} {2,-15} {3,-15} {4}" -f \
                            ($name -replace '(.{37}).+', '$1...'),
                            ($id -replace '(.{27}).+', '$1...'),
                            $version,
                            $available,
                            $source
                    }
                }
                
                Write-Host -NoNewline $prefix$selected
                Write-Host $displayLine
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
