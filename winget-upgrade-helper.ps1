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
        -not [string]::IsNullOrWhiteSpace($_) -and 
        -not $_.Trim().StartsWith('---') -and
        -not $_.Trim().StartsWith('Name') -and
        -not $_.Contains('up to date') -and
        -not $_.Contains('No installed package found') -and
        -not $_.Contains('No updates available') -and
        -not $_.Contains('package(s) have version numbers that cannot be determined') -and
        -not $_.Contains('The source requires the current machine')  # Skip source agreement messages
    }
    
    $updates = @()
    
    foreach ($line in $lines) {
        $line = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
            continue
        }
        
        Write-Debug "Processing line: $line"
        
        # Format 1: Name ID Version Available [Source]
        if ($line -match '^(.+?)\s+([a-zA-Z0-9.]+(?:\.[a-zA-Z0-9]+)*)\s+([\d.]+(?:\.[\d]+)*)\s+([\d.]+(?:\.[\d]+)*|Unknown|winget)(?:\s+([^\s]+))?') {
            $name = $matches[1].Trim()
            $id = $matches[2]
            $version = $matches[3]
            $available = $matches[4]
            $source = if ($matches[5]) { $matches[5] } else { 'winget' }
            
            # Clean up the available version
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
            continue
        }
        # Format 2: Name (Version) -> Available
        elseif ($line -match '^(.+?)\s+\(([\d.]+(?:\.[\d]+)*)(?:\s*->\s*([\d.]+(?:\.[\d]+)*|Unknown))?\)') {
            $name = $matches[1].Trim()
            $version = $matches[2]
            $available = if ($matches[3]) { $matches[3] } else { 'Unknown' }
            
            # Try to extract ID if present in the line
            $id = if ($line -match '\b([a-zA-Z0-9]+\.[a-zA-Z0-9.]+)\b') { 
                $matches[1] 
            } else { 
                # Create a simple ID from the name if not found
                ($name -replace '[^a-zA-Z0-9]', '.').Trim('.')
            }
            
            $updates += [PSCustomObject]@{
                Name = $name
                Id = $id
                Version = $version
                Available = $available
                Source = 'winget'
                Selected = $false
            }
            continue
        }
        # Format 3: Name Version [Available] [Source]
        elseif ($line -match '^([^\s]+(?:\s+[^\s]+)*?)\s+([\d.]+(?:\.[\d]+)*)(?:\s+([\d.]+(?:\.[\d]+)*|Unknown|winget)(?:\s+([^\s]+))?)?') {
            $name = $matches[1].Trim()
            $version = $matches[2]
            $available = if ($matches[3]) { $matches[3] } else { 'Unknown' }
            $source = if ($matches[4]) { $matches[4] } else { 'winget' }
            
            # Try to extract ID if present
            $id = if ($line -match '\b([a-zA-Z0-9]+\.[a-zA-Z0-9.]+)\b') { 
                $matches[1] 
            } else { 
                ($name -replace '[^a-zA-Z0-9]', '.').Trim('.')
            }
            
            # Clean up the available version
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
            continue
        }
        
        Write-Debug "Could not parse line: $line"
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
            
            # Display packages for current page
            $endIndex = [Math]::Min($pageStart + $windowHeight - 1, $Packages.Count - 1)
            
            for ($i = $pageStart; $i -le $endIndex; $i++) {
                $pkg = $Packages[$i]
                $prefix = if ($i -eq $cursorPos) { "->" } else { "  " }
                $selection = if ($pkg.Selected) { "[X]" } else { "[ ]" }
                $versionInfo = "$($pkg.Version) -> $($pkg.Available)"
                $displayText = "$prefix $selection $($pkg.Name) ($versionInfo)"
                
                # Truncate if too long
                if ($displayText.Length -gt [Console]::WindowWidth - 5) {
                    $displayText = $displayText.Substring(0, [Console]::WindowWidth - 8) + "..."
                }
                
                Write-Host $displayText
            }
            
            # Display page info if there are multiple pages
            if ($Packages.Count -gt $windowHeight) {
                $currentPage = [Math]::Floor($pageStart / $windowHeight) + 1
                $totalPages = [Math]::Ceiling($Packages.Count / $windowHeight)
                Write-Host ("`nPage {0} of {1}" -f $currentPage, $totalPages)
            }
            
            # Display instructions
            Write-Host "`n[Space] Toggle  [Enter] Confirm  [Q] Quit" -ForegroundColor DarkGray
        
            # Get user input
            try {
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
            } catch {
                # Ignore any key reading errors and continue
                Start-Sleep -Milliseconds 100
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
