# Winget Upgrade Helper - Simple Version
# Lists available winget upgrades with a basic menu

# Set error action preference
$ErrorActionPreference = 'Stop'

# Winget path
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Function to get available updates as objects
function Get-AvailableUpdates {
    # Show loading message
    Write-Host "`n=== Loading available updates... Please wait... ===" -ForegroundColor Yellow
    
    try {
        $output = & $wingetPath upgrade --disable-interactivity --accept-source-agreements
        $updates = @()
        
        # Clear the loading message
        [Console]::SetCursorPosition(0, [Console]::CursorTop - 1)
        [Console]::WriteLine(("`r" + (" " * 80) + "`r").ToString())  # Clear the loading line
        
        # Skip the header lines (first 2 lines)
        for ($i = 2; $i -lt $output.Count; $i++) {
            $line = $output[$i].Trim()
            if ($line -match '^(.+?)\s{2,}(.+?)\s{2,}(\S+)\s+(\S+)\s*$') {
                $updates += [PSCustomObject]@{
                    Name     = $matches[1].Trim()
                    Id       = $matches[2].Trim()
                    Version  = $matches[3].Trim()
                    Available = $matches[4].Trim()
                    Selected = $false
                }
            }
        }
    
        return $updates
    } catch {
        Write-Host "Error retrieving updates: $_" -ForegroundColor Red
        return @()
    }
}

# Function to install specific packages
function Install-SelectedPackages {
    param(
        [Parameter(Mandatory=$true)]
        [array]$Packages
    )
    
    $selectedPackages = $Packages | Where-Object { $_.Selected }
    
    if ($selectedPackages.Count -eq 0) {
        Write-Host "`nNo packages selected for installation." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`n=== The following packages will be installed: ===" -ForegroundColor Yellow
    foreach ($pkg in $selectedPackages) {
        Write-Host "- $($pkg.Name) ($($pkg.Id)) - $($pkg.Version) -> $($pkg.Available)"
    }
    
    $confirm = Read-Host "`nProceed with installation? (Y/N)"
    if ($confirm -ne 'Y' -and $confirm -ne 'y') {
        Write-Host "Installation cancelled." -ForegroundColor Yellow
        return
    }
    
    $successCount = 0
    $failedCount = 0
    
    foreach ($pkg in $selectedPackages) {
        Write-Host "`n=== Installing $($pkg.Name) ($($pkg.Id))... ===" -ForegroundColor Yellow
        
        # Try with --id first
        $process = Start-Process -FilePath $wingetPath -ArgumentList @(
            'upgrade',
            '--id', $pkg.Id,
            '--disable-interactivity',
            '--accept-source-agreements',
            '--silent',
            '--accept-package-agreements',
            '--accept-source-agreements'
        ) -NoNewWindow -PassThru -Wait
        
        if ($process.ExitCode -ne 0) {
            # If that fails, try with --name as fallback
            Write-Host "Attempting alternative installation method..." -ForegroundColor Yellow
            $process = Start-Process -FilePath $wingetPath -ArgumentList @(
                'upgrade',
                '--name', "$($pkg.Name)",
                '--disable-interactivity',
                '--accept-source-agreements',
                '--silent',
                '--accept-package-agreements',
                '--accept-source-agreements'
            ) -NoNewWindow -PassThru -Wait
        }
        
        if ($process.ExitCode -eq 0) {
            Write-Host "Successfully installed $($pkg.Name)" -ForegroundColor Green
            $successCount++
        } else {
            Write-Host "Failed to install $($pkg.Name) (Exit code: $($process.ExitCode))" -ForegroundColor Red
            $failedCount++
        }
    }
    
    # Show summary
    Write-Host "`n=== Installation Summary ===" -ForegroundColor Cyan
    Write-Host "Successfully installed: $successCount" -ForegroundColor Green
    if ($failedCount -gt 0) {
        Write-Host "Failed to install: $failedCount" -ForegroundColor Red
    }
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
    $exitKey = [System.ConsoleKey]::Enter
    $selectionMade = $false
    
    while (-not $selectionMade) {
        # Clear console and show header
        Clear-Host
        Write-Host "=== Select Packages to Upgrade ===" -ForegroundColor Cyan
        Write-Host "Use Up/Down arrows to navigate, Space to select, Enter to confirm, Q to quit"
        Write-Host ("-" * 80)
        
        # Display packages
        for ($i = 0; $i -lt $Packages.Count; $i++) {
            $pkg = $Packages[$i]
            $prefix = if ($i -eq $cursorPos) { "->" } else { "  " }
            $status = if ($pkg.Selected) { "[X]" } else { "[ ]" }
            Write-Host ("{0} {1,-3} {2,-40} {3,-15} {4,-15}" -f 
                $prefix, $status, 
                ($pkg.Name.Substring(0, [Math]::Min($pkg.Name.Length, 35)) + (if ($pkg.Name.Length -gt 35) { "..." } else { "" })),
                $pkg.Version,
                $pkg.Available)
        }
        
        # Get user input
        $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
        
        switch ($key.VirtualKeyCode) {
            38 { # Up arrow
                $cursorPos = [Math]::Max(0, $cursorPos - 1)
            }
            40 { # Down arrow
                $cursorPos = [Math]::Min($Packages.Count - 1, $cursorPos + 1)
            }
            32 { # Space
                $Packages[$cursorPos].Selected = -not $Packages[$cursorPos].Selected
            }
            13 { # Enter
                $selectionMade = $true
            }
            81 { # Q
                return $null
            }
        }
    }
    
    return $Packages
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
