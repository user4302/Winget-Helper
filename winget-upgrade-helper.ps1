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
    
    # Management section
    Write-Host "`n=== Management ===" -ForegroundColor Green
    Write-Host "4. Download offline installers"
    Write-Host "5. Export updates to file"
    Write-Host "6. Import updates from file"
    
    # System section
    Write-Host "`n=== System ===" -ForegroundColor Green
    Write-Host "7. Check winget version"
    Write-Host "8. View logs"
    
    Write-Host "`n0. Quit" -ForegroundColor Red
}

# Helper function to pause and wait for user input
function Pause-ForUser {
    Write-Host "`nPress any key to continue..."
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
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
        $selection = Read-Host "`nPlease make a selection (0-8)"
        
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
            '4' { # Download offline installers
                Write-Host "`n=== Download offline installers ===" -ForegroundColor Yellow
                $updates = Get-AvailableUpdates
                if ($updates.Count -gt 0) {
                    $downloadDir = Read-Host "Enter download directory (leave empty for default)"
                    if ([string]::IsNullOrWhiteSpace($downloadDir)) {
                        $downloadDir = Join-Path $env:USERPROFILE "Downloads\WingetPackages"
                    }
                    Write-Host "Downloading packages to: $downloadDir" -ForegroundColor Green
                    # Add actual download logic here
                } else {
                    Write-Host "No updates available to download." -ForegroundColor Yellow
                }
                Pause-ForUser
            }
            '5' { # Export updates to file
                Write-Host "`n=== Export updates to file ===" -ForegroundColor Yellow
                $updates = Get-AvailableUpdates
                if ($updates.Count -gt 0) {
                    $exportPath = Read-Host "Enter export file path (leave empty for default)"
                    if ([string]::IsNullOrWhiteSpace($exportPath)) {
                        $exportPath = Join-Path $env:USERPROFILE "Downloads\winget_updates_$(Get-Date -Format 'yyyyMMdd').txt"
                    }
                    Write-Host "Exporting updates to: $exportPath" -ForegroundColor Green
                    # Add actual export logic here
                } else {
                    Write-Host "No updates available to export." -ForegroundColor Yellow
                }
                Pause-ForUser
            }
            '6' { # Import updates from file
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
            '7' { # Check winget version
                Write-Host "`n=== Winget Version ===" -ForegroundColor Yellow
                & $wingetPath --version
                Pause-ForUser
            }
            '8' { # View logs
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
