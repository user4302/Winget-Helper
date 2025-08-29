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
        $output = $null
        $tempFile = [System.IO.Path]::GetTempFileName()
        
        # First try with the list command
        try {
            $process = Start-Process -FilePath $wingetPath -ArgumentList @('list', '--upgrade-available', '--accept-source-agreements') `
                -NoNewWindow -Wait -PassThru -RedirectStandardOutput $tempFile -RedirectStandardError "$tempFile.error"
            
            if ($process.ExitCode -eq 0) {
                $output = Get-Content -Path $tempFile -Raw -ErrorAction SilentlyContinue
            } else {
                $errorOutput = Get-Content -Path "$tempFile.error" -Raw -ErrorAction SilentlyContinue
                Write-Host "Winget list command failed with exit code $($process.ExitCode)" -ForegroundColor Yellow
                if ($errorOutput) {
                    Write-Host "Error output: $errorOutput" -ForegroundColor Yellow
                }
            }
        } catch {
            Write-Host "Error running winget list: $_" -ForegroundColor Yellow
        }
        
        # If no output or empty output, try with the upgrade command
        if ([string]::IsNullOrWhiteSpace($output)) {
            try {
                $process = Start-Process -FilePath $wingetPath -ArgumentList @('upgrade', '--include-unknown', '--accept-source-agreements') `
                    -NoNewWindow -Wait -PassThru -RedirectStandardOutput $tempFile -RedirectStandardError "$tempFile.error"
                
                if ($process.ExitCode -eq 0) {
                    $output = Get-Content -Path $tempFile -Raw -ErrorAction SilentlyContinue
                } else {
                    $errorOutput = Get-Content -Path "$tempFile.error" -Raw -ErrorAction SilentlyContinue
                    Write-Host "Winget upgrade command failed with exit code $($process.ExitCode)" -ForegroundColor Yellow
                    if ($errorOutput) {
                        Write-Host "Error output: $errorOutput" -ForegroundColor Yellow
                    }
                }
            } catch {
                Write-Host "Error running winget upgrade: $_" -ForegroundColor Yellow
            }
        }
        
        # Clean up temp files
        Remove-Item -Path $tempFile -Force -ErrorAction SilentlyContinue
        Remove-Item -Path "$tempFile.error" -Force -ErrorAction SilentlyContinue
        
        # Save output for debugging
        if ($output) {
            $output | Out-File -FilePath "$env:TEMP\winget_upgrade_output.txt" -Force
        } else {
            Write-Host "No output received from winget commands." -ForegroundColor Yellow
            return @()
        }
        
        $updates = @()
        
        # Clear the loading message
        [Console]::SetCursorPosition(0, [Console]::CursorTop - 1)
        [Console]::WriteLine("`r" + (" " * 80) + "`r")  # Clear the loading line
        # Check if there are no updates available
        if ([string]::IsNullOrWhiteSpace($output) -or 
            $output -match 'No installed package found matching input criteria' -or 
            $output -match 'No updates available' -or
            $output -match 'No package found') {
            Write-Host "No updates available." -ForegroundColor Yellow
            return $updates
        }
        
        # Try to parse the output as a table
        try {
            # Split the output into lines and clean them up
            $lines = $output -split "[\r\n]" | Where-Object { 
                -not [string]::IsNullOrWhiteSpace($_) -and 
                -not $_.Trim().StartsWith('---') -and
                -not $_.Trim().StartsWith('Name') -and
                -not $_.Trim().StartsWith('Found') -and
                -not $_.Contains('up to date')
            }
            
            # Process each line that looks like a package entry
            foreach ($line in $lines) {
                $line = $line.Trim()
                
                # Skip empty lines and separators
                if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
                    continue
                }
                
                # Try to extract package info using a more flexible approach
                $parts = $line -split '\s{2,}' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
                
                if ($parts.Count -ge 4) {
                    $name = $parts[0].Trim()
                    $id = $parts[1].Trim()
                    $version = $parts[2].Trim()
                    $available = $parts[3].Trim()
                    
                    # Skip invalid entries
                    if ($name -eq '---' -or $id -eq '---' -or $version -eq '---' -or $available -eq '---') {
                        continue
                    }
                    
                    $update = New-Object PSObject -Property @{
                        Name = $name
                        Id = $id
                        Version = $version
                        Available = $available
                        Selected = $false
                    }
                    $updates += $update
                }
            }
        } catch {
            Write-Host "Error parsing winget output: $_" -ForegroundColor Red
            Write-Host "Raw output saved to $env:TEMP\winget_upgrade_output.txt" -ForegroundColor Yellow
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
        Write-Host "No packages selected for installation." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nThe following packages will be installed:" -ForegroundColor Cyan
    $selectedPackages | ForEach-Object { 
        $newVersion = if ($_.Available -eq 'winget') { 'latest' } else { $_.Available }
        Write-Host ("- {0} (Current: {1} -> New: {2})" -f $_.Name, $_.Version, $newVersion)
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
        $pkgName = $pkg.Name
        $pkgId = $pkg.Id
        $targetVersion = $pkg.Available
        
        Write-Host ("`n=== Installing {0} ===" -f $pkgName) -ForegroundColor Cyan
        
        # Try different installation methods in order of specificity
        $methods = @(
            @{ Type = 'id'; Args = @('upgrade', '--id', $pkgId, '--version', $targetVersion, '--disable-interactivity', '--accept-source-agreements', '--silent') },
            @{ Type = 'id'; Args = @('upgrade', '--id', $pkgId, '--disable-interactivity', '--accept-source-agreements', '--silent') },
            @{ Type = 'name'; Args = @('upgrade', '--name', $pkgName, '--version', $targetVersion, '--disable-interactivity', '--accept-source-agreements', '--silent') },
            @{ Type = 'name'; Args = @('upgrade', '--name', $pkgName, '--disable-interactivity', '--accept-source-agreements', '--silent') }
        )
        
        $success = $false
        $lastError = $null
        
        foreach ($method in $methods) {
            if ($method.Type -eq 'id' -and [string]::IsNullOrEmpty($pkgId)) { continue }
            if ($method.Type -eq 'name' -and [string]::IsNullOrEmpty($pkgName)) { continue }
            
            $methodDesc = if ($method.Args -contains '--version') { 
                "with exact version" 
            } else { 
                "with latest version" 
            }
            
            Write-Host ("Trying to install using {0} {1}..." -f $method.Type.ToUpper(), $methodDesc) -ForegroundColor DarkGray
            
            $process = Start-Process -FilePath $wingetPath -ArgumentList $method.Args -NoNewWindow -Wait -PassThru -RedirectStandardOutput "$env:TEMP\winget_stdout.txt" -RedirectStandardError "$env:TEMP\winget_stderr.txt"
            
            if ($process.ExitCode -eq 0) {
                $success = $true
                Write-Host ("Successfully installed {0}" -f $pkgName) -ForegroundColor Green
                $successCount++
                break
            } else {
                $errorOutput = Get-Content "$env:TEMP\winget_stderr.txt" -Raw -ErrorAction SilentlyContinue
                if ([string]::IsNullOrWhiteSpace($errorOutput)) {
                    $errorOutput = Get-Content "$env:TEMP\winget_stdout.txt" -Raw -ErrorAction SilentlyContinue
                }
                $lastError = $errorOutput.Trim()
                Write-Host ("Attempt failed: {0}" -f ($lastError -split "`n" | Select-Object -First 1)) -ForegroundColor DarkGray
            }
        }
        
        if (-not $success) {
            $errorMsg = "Failed to install $pkgName"
            if ($lastError) {
                $errorMsg += ": $($lastError -replace "`r?`n", ' ' -replace '\s+', ' ' -replace '^[^a-zA-Z0-9]', '')"
            } else {
                $errorMsg += " (Unknown error)"
            }
            
            Write-Host $errorMsg -ForegroundColor Red
            $failedPackages += $errorMsg
            $failCount++
        }
    }
    
    # Show installation summary
    Write-Host "`n=== Installation Summary ===" -ForegroundColor Cyan
    Write-Host ("Successfully installed: {0}" -f $successCount) -ForegroundColor Green
    
    if ($failCount -gt 0) {
        Write-Host ("Failed to install: {0}" -f $failCount) -ForegroundColor Red
        Write-Host "`nFailed packages:" -ForegroundColor Yellow
        $failedPackages | ForEach-Object { Write-Host ("- {0}" -f $_) }
        
        Write-Host "`nTroubleshooting tips:" -ForegroundColor Yellow
        Write-Host "1. Make sure you have sufficient permissions (run as Administrator)"
        Write-Host "2. Check if the package name or ID is correct"
        Write-Host "3. Try running 'winget upgrade' manually to see more detailed error messages"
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
