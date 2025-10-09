# Winget Upgrade Helper - Simple Version
# Lists available winget upgrades with a basic menu

# Set error action preference
$ErrorActionPreference = 'Stop'

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# Check if winget is installed
$wingetPath = Get-Command winget -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source

if (-not $wingetPath) {
    Write-Host "Winget is not installed or not in the system PATH. Please install Winget first." -ForegroundColor Red
    exit 1
}

# List of required modules
$requiredModules = @('powershell-yaml')

# Check for missing modules
$missingModules = @()
foreach ($module in $requiredModules) {
    if (-not (Get-Module -ListAvailable -Name $module)) {
        $missingModules += $module
    }
}

# Install missing modules if any
if ($missingModules.Count -gt 0) {
    try {
        Write-Host "Installing missing modules: $($missingModules -join ', ')" -ForegroundColor Yellow
        Install-Module -Name $missingModules -Scope CurrentUser -Force -ErrorAction Stop
        
        # Import the modules after installation
        foreach ($module in $requiredModules) {
            try {
                Import-Module $module -Force -ErrorAction Stop
            }
            catch {
                Write-Host "Failed to import module $module : $_" -ForegroundColor Red
                exit 1
            }
        }
        Write-Host "Successfully installed and imported required modules." -ForegroundColor Green
    }
    catch {
        Write-Host "Failed to install required modules: $_" -ForegroundColor Red
        Write-Host "Please install the required modules manually by running:" -ForegroundColor Yellow
        Write-Host "Install-Module -Name $($missingModules -join ', ') -Scope CurrentUser -Force" -ForegroundColor Cyan
        exit 1
    }
}

# Function to get available updates as objects
function Get-AvailableUpdates {
    [CmdletBinding()]
    param()
    
    # Show loading message
    Write-Host "`n=== Loading available updates... Please wait... ===" -ForegroundColor Yellow
    
    try {
        Write-Host "Using direct winget command..." -ForegroundColor Cyan
        
        # First, try with JSON output if available (winget 1.2+)
        try {
            $output = & $wingetPath upgrade --include-unknown --accept-source-agreements --output json 2>$null
            
            if ($output -and $output[0] -eq '[') {
                $updatesJson = $output | ConvertFrom-Json
                $updates = @()
                
                foreach ($pkg in $updatesJson) {
                    $updates += [PSCustomObject]@{
                        Name      = $pkg.Name
                        Id        = $pkg.Id
                        Version   = $pkg.InstalledVersion
                        Available = $pkg.AvailableVersion
                        Source    = $pkg.Source
                        Selected  = $false
                        RawLine   = "$($pkg.Name) $($pkg.Id) $($pkg.InstalledVersion) $($pkg.AvailableVersion) $($pkg.Source)"
                    }
                }
                
                if ($updates.Count -gt 0) {
                    Write-Host "Found $($updates.Count) available updates using JSON output." -ForegroundColor Green
                    return $updates
                }
            }
        }
        catch {
            Write-Debug "JSON output not available, falling back to text parsing"
        }
        
        # Fall back to text parsing if JSON output isn't available
        Write-Host "Running: winget upgrade --include-unknown --accept-source-agreements" -ForegroundColor Gray
        $output = & $wingetPath upgrade --include-unknown --accept-source-agreements 2>&1 | Out-String
        
        # Debug: Show raw output
        # Write-Debug "=== Raw Winget Upgrade Output ==="
        # Write-Debug $output
        # Write-Debug "=== End Raw Output ==="
        
        # Parse the output
        $updates = @()
        $startParsing = $false
        
        foreach ($line in ($output -split "`r?`n")) {
            $trimmed = $line.Trim()
            
            # Skip empty lines and headers
            if (-not $trimmed -or $trimmed -match '^-+$') {
                continue
            }
            
            # Look for the header line to start parsing
            if ($trimmed -match 'Name\s+Id\s+Version\s+Available\s+Source') {
                $startParsing = $true
                continue
            }
            
            if ($startParsing) {
                # Split the line into parts, handling spaces in package names
                $parts = $trimmed -split '\s{2,}'
                
                if ($parts.Count -ge 5) {
                    # Reconstruct the name from all parts except the last 4 (ID, Version, Available, Source)
                    $name = $parts[0..($parts.Count - 5)] -join ' '
                    $id = $parts[$parts.Count - 4]
                    $version = $parts[$parts.Count - 3]
                    $available = $parts[$parts.Count - 2]
                    $source = $parts[$parts.Count - 1]
                    
                    $updates += [PSCustomObject]@{
                        Name      = $name.Trim()
                        Id        = $id.Trim()
                        Version   = $version.Trim()
                        Available = $available.Trim()
                        Source    = $source.Trim()
                        Selected  = $false
                        RawLine   = $trimmed
                    }
                }
            }
        }
        
        # If no updates found, try alternative methods
        if ($updates.Count -eq 0) {
            Write-Host "No updates found with standard command, trying alternative method..." -ForegroundColor Yellow
            $output = & $wingetPath list --upgrade-available --include-unknown --accept-source-agreements 2>&1 | Out-String
            
            # Parse the output again
            $startParsing = $false
            
            foreach ($line in ($output -split "`r?`n")) {
                $trimmed = $line.Trim()
                
                if (-not $trimmed -or $trimmed -match '^-+$') {
                    continue
                }
                
                if ($trimmed -match 'Name\s+Id\s+Version\s+Available\s+Source') {
                    $startParsing = $true
                    continue
                }
                
                if ($startParsing) {
                    $parts = $trimmed -split '\s{2,}'
                    
                    if ($parts.Count -ge 5) {
                        $name = $parts[0..($parts.Count - 5)] -join ' '
                        $id = $parts[$parts.Count - 4]
                        $version = $parts[$parts.Count - 3]
                        $available = $parts[$parts.Count - 2]
                        $source = $parts[$parts.Count - 1]
                        
                        $updates += [PSCustomObject]@{
                            Name      = $name.Trim()
                            Id        = $id.Trim()
                            Version   = $version.Trim()
                            Available = $available.Trim()
                            Source    = $source.Trim()
                            Selected  = $false
                            RawLine   = $trimmed
                        }
                    }
                }
            }
        }
        
        # If still no updates, check if there are any installed packages
        if ($updates.Count -eq 0) {
            Write-Host "No updates found. Checking for installed packages..." -ForegroundColor Yellow
            $installed = & $wingetPath list --accept-source-agreements 2>&1 | Out-String
            
            if (-not [string]::IsNullOrWhiteSpace($installed) -and $installed -notmatch 'No installed package found') {
                Write-Host "Found installed packages but no updates available." -ForegroundColor Green
            }
            else {
                Write-Host "No installed packages found or unable to determine updates." -ForegroundColor Yellow
            }
        }
        else {
            Write-Host "Found $($updates.Count) available updates." -ForegroundColor Green
        }
        
        return $updates
        
    }
    catch {
        Write-Host "Error retrieving updates: $_" -ForegroundColor Red
        if ($output) {
            Write-Host "Command output was: $output" -ForegroundColor Yellow
        }
        return @()
    }
}

# Helper function to parse winget text output into structured objects
function Parse-WingetTextOutput {
    param([string]$output)
    
    Write-Debug "=== Parsing winget output ==="
    Write-Debug $output
    
    $updates = @()
    $inUpdatesSection = $false
    $headerSkipped = $false
    
    foreach ($line in ($output -split "`r?`n")) {
        $trimmed = $line.Trim()
        
        # Skip empty lines and progress indicators
        if ([string]::IsNullOrWhiteSpace($trimmed) -or 
            $trimmed -match '^[\\/|\-\s]+$' -or
            $trimmed.StartsWith('\\') -or
            $trimmed.StartsWith('|') -or
            $trimmed.StartsWith('/')) {
            continue
        }
        
        # Check if we've reached the updates section
        if ($trimmed -match '^Name\s+Id\s+Version\s+Available\s+Source') {
            $inUpdatesSection = $true
            $headerSkipped = $true
            continue
        }
        
        # Skip the separator line
        if ($trimmed -match '^-+$') {
            continue
        }
        
        # If we're in the updates section, parse the package line
        if ($inUpdatesSection) {
            # Skip any lines that don't look like package entries
            if ($trimmed -notmatch '\S+\s+\S+\s+\S+\s+\S+\s+\S+') {
                continue
            }
            
            # Split the line into parts, handling spaces in package names
            $parts = $trimmed -split '\s+', 5 | Where-Object { $_ -ne '' }
            
            if ($parts.Count -ge 5) {
                # Reconstruct the name from all parts except the last 4 (ID, Version, Available, Source)
                $name = $parts[0..($parts.Count - 5)] -join ' '
                $id = $parts[$parts.Count - 4]
                $version = $parts[$parts.Count - 3]
                $available = $parts[$parts.Count - 2]
                $source = $parts[$parts.Count - 1]
                
                $updates += [PSCustomObject]@{
                    Name      = $name.Trim()
                    Id        = $id.Trim()
                    Version   = $version.Trim()
                    Available = $available.Trim()
                    Source    = $source.Trim()
                    Selected  = $false
                    RawLine   = $trimmed
                }
            }
        }
        # Check for end of updates section
        if ($inUpdatesSection -and $trimmed -match '^\d+ upgrades? available') {
            $inUpdatesSection = $false
            continue
        }
        
        # Check for packages that require explicit targeting
        if ($trimmed -match 'The following packages have an upgrade available, but require explicit targeting for upgrade') {
            $inUpdatesSection = $false
            continue
        }
    }
    
    # If we didn't find any updates using the header-based parsing, try a more permissive approach
    if ($updates.Count -eq 0) {
        foreach ($line in ($output -split "`r?`n")) {
            $trimmed = $line.Trim()
            
            # Skip lines that don't look like package entries
            if ($trimmed -notmatch '\S+\s+\S+\s+\S+\s+\S+\s+\S+') {
                continue
            }
            
            # Skip header lines
            if ($trimmed -match '^Name\s+Id\s+Version' -or $trimmed -match '^-+$') {
                continue
            }
            
            # Split the line into parts, handling spaces in package names
            $parts = $trimmed -split '\s+', 5 | Where-Object { $_ -ne '' }
            
            if ($parts.Count -ge 5) {
                # Reconstruct the name from all parts except the last 4 (ID, Version, Available, Source)
                $name = $parts[0..($parts.Count - 5)] -join ' '
                $id = $parts[$parts.Count - 4]
                $version = $parts[$parts.Count - 3]
                $available = $parts[$parts.Count - 2]
                $source = $parts[$parts.Count - 1]
                
                $updates += [PSCustomObject]@{
                    Name      = $name.Trim()
                    Id        = $id.Trim()
                    Version   = $version.Trim()
                    Available = $available.Trim()
                    Source    = $source.Trim()
                    Selected  = $false
                    RawLine   = $trimmed
                }
            }
        }
    }
    Write-Debug "Found $($updates.Count) updates"
    return $updates
}

# Function to check if running as administrator
function Test-IsAdmin {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Function to install specific packages
function Install-SelectedPackages {
    param(
        [Parameter(Mandatory = $true)]
        [array]$Packages
    )
    
    if ($Packages.Count -eq 0) {
        Write-Host "No packages selected for installation." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nThe following packages will be installed/upgraded:" -ForegroundColor Cyan
    foreach ($pkg in $Packages) {
        Write-Host "- $($pkg.Name) [$($pkg.InstallerType)] $($pkg.InstallerUrl)" -ForegroundColor White
    }
    
    $confirmation = Read-Host "`nProceed with installation? (Y/N)"
    if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
        Write-Host "Installation cancelled." -ForegroundColor Yellow
        return
    }
    
    foreach ($pkg in $Packages) {
        $installerPath = $pkg.InstallerUrl
        $installerType = $pkg.InstallerType.ToLower()
        
        Write-Host "`nInstalling $($pkg.Name)..." -ForegroundColor Cyan
        Write-Host "Installer: $installerPath" -ForegroundColor Gray
        Write-Host "Type: $installerType" -ForegroundColor Gray
        
        try {
            # Check if running as admin
            $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
            
            # Always use Start-Process with Verb = "runas" for elevation
            $processArgs = @{
                FilePath     = $null
                ArgumentList = @()
                Wait         = $true
                NoNewWindow  = $false
                PassThru     = $true
                ErrorAction  = 'Stop'
            }

            switch -Wildcard ($installerType) {
                "msi" {
                    $processArgs.FilePath = "msiexec.exe"
                    $processArgs.ArgumentList = @("/i", "`"$installerPath`"", "/qn", "/norestart")
                    $processArgs.Verb = "runas"
                }
                "exe" {
                    $processArgs.FilePath = $installerPath
                    $processArgs.ArgumentList = @("/S", "/silent", "/verysilent", "/norestart")
                    $processArgs.Verb = "runas"
                }
                "msix" {
                    $processArgs.FilePath = "powershell.exe"
                    $processArgs.ArgumentList = @("-NoProfile", "-Command", "Add-AppxPackage -Path `"$installerPath`" -ForceApplicationShutdown")
                    $processArgs.Verb = "runas"
                }
                "appx" {
                    $processArgs.FilePath = "powershell.exe"
                    $processArgs.ArgumentList = @("-NoProfile", "-Command", "Add-AppxPackage -Path `"$installerPath`" -ForceApplicationShutdown")
                    $processArgs.Verb = "runas"
                }
                "appxbundle" {
                    $processArgs.FilePath = "powershell.exe"
                    $processArgs.ArgumentList = @("-NoProfile", "-Command", "Add-AppxPackage -Path `"$installerPath`" -ForceApplicationShutdown")
                    $processArgs.Verb = "runas"
                }
                "nullsoft" {
                    $processArgs.FilePath = $installerPath
                    $processArgs.ArgumentList = @("/S")
                    $processArgs.WorkingDirectory = Split-Path $installerPath -Parent
                    $processArgs.Verb = "runas"
                }
                "inno" {
                    $processArgs.FilePath = $installerPath
                    $processArgs.ArgumentList = @("/VERYSILENT", "/NORESTART")
                    $processArgs.WorkingDirectory = Split-Path $installerPath -Parent
                    $processArgs.Verb = "runas"
                }
                "wix" {
                    $processArgs.FilePath = "msiexec.exe"
                    $processArgs.ArgumentList = @("/i", "`"$installerPath`"", "/qn", "/norestart")
                    $processArgs.Verb = "runas"
                }
                default {
                    Write-Host "Unsupported installer type: $installerType. Trying default silent installation..." -ForegroundColor Yellow
                    $processArgs.FilePath = $installerPath
                    $processArgs.ArgumentList = @("/S")
                    $processArgs.WorkingDirectory = Split-Path $installerPath -Parent
                    $processArgs.Verb = "runas"
                }
            }
            
            Write-Host "Running: $($processArgs.FilePath) $($processArgs.ArgumentList -join ' ')" -ForegroundColor Gray
            
            # Start the process
            $process = Start-Process @processArgs
            $exitCode = $process.ExitCode
            
            if ($exitCode -eq 0 -or $exitCode -eq 3010) {
                # 3010 is a common success code for reboots
                Write-Host "Successfully installed $($pkg.Name)" -ForegroundColor Green
                if ($exitCode -eq 3010) {
                    Write-Host "A reboot is required to complete the installation." -ForegroundColor Yellow
                }
            }
            else {
                Write-Host "Installation failed with exit code: $exitCode" -ForegroundColor Red
            }
        }
        catch [System.ComponentModel.Win32Exception] {
            if ($_.Exception.NativeErrorCode -eq 740) {
                # ERROR_ELEVATION_REQUIRED
                Write-Host "`nAdministrator privileges are required to install $($pkg.Name)." -ForegroundColor Red
                Write-Host "Please run this script as Administrator or provide admin credentials when prompted." -ForegroundColor Yellow
                Write-Host "To install manually, run the following command in an elevated PowerShell window:" -ForegroundColor Yellow
                Write-Host "Start-Process -FilePath `"$installerPath`" -Verb RunAs -ArgumentList `"$($processArgs.ArgumentList -join ' ')`"" -ForegroundColor Cyan
            }
            else {
                Write-Host "Error installing $($pkg.Name): $_" -ForegroundColor Red
                Write-Host "You may need to install this package manually." -ForegroundColor Yellow
            }
        }
        catch {
            Write-Host "Error installing $($pkg.Name): $_" -ForegroundColor Red
            Write-Host "You may need to install this package manually." -ForegroundColor Yellow
        }
    }
    
    Write-Host "`nInstallation process completed." -ForegroundColor Green
}

# Function for interactive package selection
function Select-PackagesInteractive {
    param(
        [Parameter(Mandatory = $true)]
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
            }
            catch {
                # Ignore errors during key read to prevent freezing
                Start-Sleep -Milliseconds 100
                continue
            }
            
            # Process key press
            switch ($key.VirtualKeyCode) {
                38 {
                    # Up arrow
                    $cursorPos = [Math]::Max(0, $cursorPos - 1)
                    # Adjust page if needed
                    if ($cursorPos -lt $pageStart) {
                        $pageStart = [Math]::Max(0, $pageStart - 1)
                    }
                }
                40 {
                    # Down arrow
                    $cursorPos = [Math]::Min($Packages.Count - 1, $cursorPos + 1)
                    # Adjust page if needed
                    if ($cursorPos -ge $pageStart + $windowHeight) {
                        $pageStart = [Math]::Min($Packages.Count - $windowHeight, $pageStart + 1)
                    }
                }
                33 {
                    # Page Up
                    $cursorPos = [Math]::Max(0, $cursorPos - $windowHeight)
                    $pageStart = [Math]::Max(0, $pageStart - $windowHeight)
                }
                34 {
                    # Page Down
                    $cursorPos = [Math]::Min($Packages.Count - 1, $cursorPos + $windowHeight)
                    $pageStart = [Math]::Min($Packages.Count - $windowHeight, $pageStart + $windowHeight)
                }
                32 {
                    # Space - Toggle selection
                    $Packages[$cursorPos].Selected = -not $Packages[$cursorPos].Selected
                }
                13 {
                    # Enter - Confirm selection
                    $selectionMade = $true
                }
                81 {
                    # Q - Quit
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
    Write-Host "6. Export updates to CSV"
    Write-Host "7. Download using CSV"
    Write-Host "8. Import updates from CSV"
    
    # System section
    Write-Host "`n=== System ===" -ForegroundColor Green
    Write-Host "9. Check winget version"
    Write-Host "10. View logs"
    
    Write-Host "`n0. Quit" -ForegroundColor Red
}

# Helper function to pause and wait for user input
function Pause-ForUser {
    Write-Host "`nPress any key to continue..."
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
}

# Function to get or create download directory
function Get-DownloadDirectory {
    # Get the actual Downloads folder path (most reliable method that respects Windows folder redirection)
    try {
        $downloadsPath = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
    }
    catch {
        # Fallback if COM object fails
        $downloadsPath = [System.Environment]::GetFolderPath('UserProfile') + '\Downloads'
    }
    
    $defaultDir = Join-Path -Path $downloadsPath -ChildPath 'winget'
    
    Write-Host "`nEnter download directory (default: $defaultDir)" -ForegroundColor Cyan
    $userInput = Read-Host "Press Enter to use default or enter a custom path"
    
    $downloadDir = if ([string]::IsNullOrWhiteSpace($userInput)) { 
        $defaultDir 
    }
    else { 
        $userInput 
    }
    
    # Create directory if it doesn't exist
    if (-not (Test-Path -Path $downloadDir)) {
        try {
            New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null
            Write-Host "Created directory: $downloadDir" -ForegroundColor Green
        }
        catch {
            Write-Host "Failed to create directory: $_" -ForegroundColor Red
            return $null
        }
    }
    
    return $downloadDir
}

# Function to download offline installers
function Download-OfflineInstallers {
    param (
        [Parameter(Mandatory = $true)]
        [array]$Packages,
        [Parameter(Mandatory = $true)]
        [string]$BaseDownloadDirectory
    )
    
    if ($Packages.Count -eq 0) {
        Write-Host "No packages selected for download." -ForegroundColor Yellow
        return
    }
    
    # Ensure base directory exists
    if (-not (Test-Path -Path $BaseDownloadDirectory)) {
        try {
            New-Item -ItemType Directory -Path $BaseDownloadDirectory -Force | Out-Null
            Write-Host "Created download directory: $BaseDownloadDirectory" -ForegroundColor Green
        }
        catch {
            Write-Host "Failed to create download directory $BaseDownloadDirectory. Error: $_" -ForegroundColor Red
            return
        }
    }
    
    Write-Host "`nThe following packages will be downloaded:" -ForegroundColor Cyan
    
    # Create formatted table
    $table = $Packages | ForEach-Object {
        [PSCustomObject]@{
            'Name'    = if ($_.Name.Length -gt 30) { $_.Name.Substring(0, 27) + '...' } else { $_.Name }
            'ID'      = if ($_.Id.Length -gt 25) { $_.Id.Substring(0, 22) + '...' } else { $_.Id }
            'Current' = $_.Version
            '→'       = '→'
            'New'     = $_.Available
        }
    }
    
    # Display the table with borders
    $table | Format-Table -AutoSize -Wrap | Out-String -Width 150 | ForEach-Object {
        $line = $_
        if ($line -match '^\s*Name\s+ID\s+Current\s+→\s+New\s*$') {
            Write-Host $line.TrimEnd() -ForegroundColor Cyan  # Header row
            Write-Host ('-' * $line.TrimEnd().Length) -ForegroundColor DarkGray  # Separator line
        }
        else {
            Write-Host $line.TrimEnd() -ForegroundColor White  # Data rows
        }
    }
    
    $confirmation = Read-Host "`nProceed with download? (Y/N)"
    if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
        Write-Host "Download cancelled." -ForegroundColor Yellow
        return
    }
    
    # Download each selected package
    foreach ($pkg in $Packages) {
        $pkgId = $pkg.Id
        $pkgName = $pkg.Name
        $pkgVersion = $pkg.Available
        
        # Create a safe directory name from package ID
        $safeDirName = $pkgId -replace '[\/:*?"<>|]', '_'
        $updateDir = Join-Path -Path $BaseDownloadDirectory -ChildPath $safeDirName
        
        # Create package directory if it doesn't exist
        if (-not (Test-Path -Path $updateDir)) {
            New-Item -ItemType Directory -Path $updateDir -Force | Out-Null
            Write-Host "Created directory: $updateDir" -ForegroundColor Green
        }
        
        Write-Host "`nDownloading $pkgName ($pkgId) version $pkgVersion..." -ForegroundColor Cyan
        
        try {
            # Build the winget download command
            $wingetArgs = @(
                'download',
                '--id', $pkgId,
                '--version', $pkgVersion,
                '--download-directory', $updateDir,
                '--accept-source-agreements',
                '--disable-interactivity'
            )
            
            Write-Host "Running: winget $($wingetArgs -join ' ')" -ForegroundColor Gray
            
            # Run winget process directly
            $process = Start-Process -FilePath $wingetPath -ArgumentList $wingetArgs -NoNewWindow -PassThru -Wait
            
            if ($process.ExitCode -eq 0) {
                Write-Host "Successfully downloaded $pkgName version $pkgVersion to $updateDir" -ForegroundColor Green
                
                # Verify files were downloaded
                $downloadedFiles = Get-ChildItem -Path $updateDir -File | 
                Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".appxbundle" }
                
                if ($downloadedFiles.Count -gt 0) {
                    Write-Host "Downloaded files:" -ForegroundColor Green
                    $downloadedFiles | ForEach-Object { Write-Host "  - $($_.Name)" }
                }
                else {
                    Write-Host "Warning: No installer files were found in the download directory." -ForegroundColor Yellow
                }
            }
            else {
                Write-Host "Failed to download $pkgName. Exit code: $($process.ExitCode)" -ForegroundColor Red
            }
        }
        catch {
            Write-Host "Error processing package $($pkg.Name): $_" -ForegroundColor Red
        }
    }
}

# Function to display a table of packages
function Show-PackageTable {
    param(
        [Parameter(Mandatory = $true)]
        [array]$Packages,
        [string]$Title = "Packages"
    )
    
    if ($Packages.Count -eq 0) {
        Write-Host "No packages to display." -ForegroundColor Yellow
        return
    }
    
    # Calculate column widths
    $maxNameLen = 40
    $maxIdLen = 30
    $maxVerLen = 15
    $maxSourceLen = 15
    
    foreach ($pkg in $Packages) {
        if ($pkg.Name.Length -gt $maxNameLen) { $maxNameLen = [Math]::Min(50, $pkg.Name.Length) }
        if ($pkg.Id.Length -gt $maxIdLen) { $maxIdLen = [Math]::Min(40, $pkg.Id.Length) }
        if ($pkg.Version -and $pkg.Version.Length -gt $maxVerLen) { $maxVerLen = [Math]::Min(20, $pkg.Version.Length) }
        if ($pkg.Source -and $pkg.Source.Length -gt $maxSourceLen) { $maxSourceLen = [Math]::Min(20, $pkg.Source.Length) }
    }
    
    $headerFormat = "{0,-5} {1,-$($maxNameLen)} {2,-$($maxIdLen)} {3,-$($maxVerLen)} {4}"
    $rowFormat = "{0,-5} {1,-$($maxNameLen)} {2,-$($maxIdLen)} {3,-$($maxVerLen)} {4}"
    
    # Display header
    Write-Host "`n$Title" -ForegroundColor Green
    Write-Host ("-" * 100)
    Write-Host ($headerFormat -f "#", "Name", "ID", "Version", "Source")
    Write-Host ("-" * 100)
    
    # Display rows
    for ($i = 0; $i -lt $Packages.Count; $i++) {
        $pkg = $Packages[$i]
        $name = $pkg.Name
        $id = $pkg.Id
        $version = $pkg.Version
        $source = $pkg.Source
        
        # Truncate long values
        if ($name.Length -gt $maxNameLen) { $name = $name.Substring(0, $maxNameLen - 3) + "..." }
        if ($id.Length -gt $maxIdLen) { $id = $id.Substring(0, $maxIdLen - 3) + "..." }
        if ($version -and $version.Length -gt $maxVerLen) { $version = $version.Substring(0, $maxVerLen - 3) + "..." }
        if ($source -and $source.Length -gt $maxSourceLen) { $source = $source.Substring(0, $maxSourceLen - 3) + "..." }
        
        Write-Host ($rowFormat -f ($i + 1), $name, $id, $version, $source)
    }
    
    Write-Host ("-" * 100)
}

# Function to search and download packages
function Search-And-DownloadPackage {
    param()
    
    # Get search term from user
    $searchTerm = Read-Host "`nEnter package name or part of name to search"
    
    if ([string]::IsNullOrWhiteSpace($searchTerm)) {
        Write-Host "Search term cannot be empty." -ForegroundColor Red
        Pause-ForUser
        return
    }
    
    Write-Host "`nSearching for '$searchTerm'..." -ForegroundColor Cyan
    
    try {
        # Run winget search command with JSON output if available
        $useJson = $true
        try {
            $searchOutput = & $wingetPath search $searchTerm --accept-source-agreements --output json 2>$null
            if (-not $searchOutput -or $searchOutput[0] -ne '[') {
                throw "JSON output not available"
            }
            
            $packages = $searchOutput | ConvertFrom-Json | ForEach-Object {
                [PSCustomObject]@{
                    Name    = $_.Name
                    Id      = $_.Id
                    Version = $_.Version
                    Source  = $_.Source
                }
            }
        }
        catch {
            # Fall back to text parsing if JSON fails
            $useJson = $false
            $searchOutput = & $wingetPath search $searchTerm --accept-source-agreements 2>&1 | Out-String
            
            # Parse the output
            $packages = @()
            $lines = $searchOutput -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
            
            # Skip header lines (first 3 lines)
            for ($i = 3; $i -lt $lines.Count; $i++) {
                $line = $lines[$i].Trim()
                
                # Skip empty lines or separator lines
                if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
                    continue
                }
                
                # Match package lines (Name, Id, Version, Source)
                if ($line -match '^([^\s]+(?:\s+[^\s]+)*?)\s+([^\s]+(?:\.[^\s]+)*)\s+([^\s]+)\s+([^\s]+)') {
                    $packages += [PSCustomObject]@{
                        Name    = $matches[1].Trim()
                        Id      = $matches[2].Trim()
                        Version = $matches[3].Trim()
                        Source  = $matches[4].Trim()
                    }
                }
            }
        }
        
        if ($packages.Count -eq 0) {
            Write-Host "No packages found matching '$searchTerm'" -ForegroundColor Yellow
            Pause-ForUser
            return
        }
        
        # Convert to format expected by Select-PackagesInteractive
        $packageObjects = @()
        foreach ($pkg in $packages) {
            $packageObjects += [PSCustomObject]@{
                Name      = $pkg.Name
                Id        = $pkg.Id
                Version   = "Unknown"  # We don't have current version from search
                Available = $pkg.Version
                Source    = $pkg.Source
                Selected  = $false
                RawLine   = "$($pkg.Name.PadRight(40).Substring(0, [Math]::Min(40, $pkg.Name.Length))) $($pkg.Id.PadRight(30).Substring(0, [Math]::Min(30, $pkg.Id.Length))) $($pkg.Version.PadRight(15).Substring(0, [Math]::Min(15, $pkg.Version.Length))) $($pkg.Source)"
            }
        }
        
        # Let user select packages using the existing interactive function
        Write-Host "`nSearch Results for '$searchTerm':" -ForegroundColor Green
        $selectedPackages = Select-PackagesInteractive -Packages $packageObjects
        
        if ($selectedPackages -and $selectedPackages.Count -gt 0) {
            # Get download directory
            $downloadDir = Get-DownloadDirectory
            if ($downloadDir) {
                # Use existing download function
                Download-OfflineInstallers -Packages $selectedPackages -BaseDownloadDirectory $downloadDir
            }
        }
        else {
            Write-Host "Download cancelled." -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "Error searching for packages: $_" -ForegroundColor Red
        if ($searchOutput) {
            Write-Host "Command output was: $searchOutput" -ForegroundColor Yellow
        }
        Pause-ForUser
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
            }
            else {
                Write-Host "Log file not found: $logFile" -ForegroundColor Red
            }
        }
    }
    else {
        Write-Host "No logs directory found." -ForegroundColor Yellow
    }
}

# Main loop
$running = $true
try {
    do {
        Show-MainMenu
        $selection = Read-Host "`nPlease make a selection (0-9)"
        
        # Clear any existing errors
        $Error.Clear()
        
        switch ($selection) {
            '0' {
                # Quit
                Write-Host "`nThank you for using Winget Upgrade Helper!" -ForegroundColor Green
                $running = $false
                break
            }
            '1' {
                # List available updates
                Write-Host "`n=== Checking for updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --disable-interactivity --accept-source-agreements
                Pause-ForUser
            }
            '2' {
                # Install specific updates
                $updates = Get-AvailableUpdates
                
                if ($updates.Count -eq 0) {
                    Write-Host "No updates available." -ForegroundColor Yellow
                    Pause-ForUser
                    continue
                }
                
                $selectedUpdates = Select-PackagesInteractive -Packages $updates
                
                if ($selectedUpdates) {
                    Install-SelectedPackages -Packages $selectedUpdates
                }
                else {
                    Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
                }
                Pause-ForUser
            }
            '3' {
                # Install all updates
                Write-Host "`n=== Installing all updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --all --disable-interactivity --accept-source-agreements
                Pause-ForUser
            }
            '4' {
                # Download pending updates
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
                        # Get the full updates list to match with selected packages
                    
                        # Convert selected updates to the format expected by Download-OfflineInstallers
                        $upgradesList = @()
                        
                        # Get the full updates list to match with selected packages
                        $allUpdates = Get-AvailableUpdates
                        foreach ($selected in $selectedUpdates) {
                            # Find the full package info from the updates list
                            $package = $allUpdates | Where-Object { $_.Id -eq $selected.Id }
                            if ($package) {
                                $upgradesList += [PSCustomObject]@{
                                    Id        = $package.Id.Trim()
                                    Name      = $package.Name.Trim()
                                    Version   = $package.Version.Trim()
                                    Available = $package.Available.Trim()
                                    Source    = $package.Source.Trim()
                                    Selected  = $false
                                }
                            }
                        }
                        if ($upgradesList.Count -gt 0) {
                            Download-OfflineInstallers -BaseDownloadDirectory $downloadDir -Packages $upgradesList
                            { { ... } }
                            Write-Host "No valid packages selected for download." -ForegroundColor Yellow
                        }
                        Pause-ForUser
                    }
                }
                else {
                    Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
                }
            }
            '5' {
                # Search and download package
                Search-And-DownloadPackage
            }
            '6' {
                # Export updates to CSV
                Write-Host "`n=== Export updates to CSV ===" -ForegroundColor Yellow
                $updates = Get-AvailableUpdates
                if ($updates.Count -gt 0) {
                    $downloadsPath = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
                    $wingetFolder = Join-Path $downloadsPath "Winget"
                    # Create Winget folder if it doesn't exist
                    if (-not (Test-Path $wingetFolder)) {
                        New-Item -ItemType Directory -Path $wingetFolder -Force | Out-Null
                    }
                    $defaultPath = Join-Path $wingetFolder "winget_updates_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
                    $exportPath = Read-Host "Enter export file path (leave empty for default)`n[$defaultPath]"
                    
                    if ([string]::IsNullOrWhiteSpace($exportPath)) {
                        $exportPath = $defaultPath
                    }
                    elseif (-not $exportPath.EndsWith('.csv')) {
                        $exportPath = "$exportPath.csv"
                    }
                    
                    try {
                        $updates | Select-Object Name, Id, Version, Available, Source | 
                        Export-Csv -Path $exportPath -NoTypeInformation -Encoding UTF8
                        Write-Host "Successfully exported $($updates.Count) updates to: $exportPath" -ForegroundColor Green
                    }
                    catch {
                        Write-Host "Error exporting updates: $_" -ForegroundColor Red
                    }
                }
                else {
                    Write-Host "No updates available to export." -ForegroundColor Yellow
                }
                Pause-ForUser
            }
            '7' {
                # Download using CSV
                Write-Host "`n=== Download updates using CSV ===" -ForegroundColor Yellow
                $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
                
                # Handle directory input
                if (Test-Path $inputPath -PathType Container) {
                    $csvFiles = @(Get-ChildItem -Path $inputPath -Filter "*.csv" -File | Select-Object -ExpandProperty FullName)
                    
                    if ($csvFiles.Count -eq 0) {
                        Write-Host "No CSV files found in directory: $inputPath" -ForegroundColor Red
                        Pause-ForUser
                        continue
                    }
                    elseif ($csvFiles.Count -eq 1) {
                        $csvPath = $csvFiles[0]
                        Write-Host "Using CSV file: $csvPath" -ForegroundColor Cyan
                    }
                    Write-Host "`nMultiple CSV files found. Please select one:" -ForegroundColor Yellow
                    for ($i = 0; $i -lt $csvFiles.Count; $i++) {
                        Write-Host "$($i + 1). $($csvFiles[$i])" -ForegroundColor Cyan
                    }
                        
                    $selectedIndex = Read-Host "`nEnter the number of the file to use"
                    if ([int]::TryParse($selectedIndex, [ref]$null) -and [int]$selectedIndex -ge 1 -and [int]$selectedIndex -le $csvFiles.Count) {
                        $csvPath = $csvFiles[[int]$selectedIndex - 1]
                    }
                    else {
                        Write-Host "Invalid selection. Please try again." -ForegroundColor Red
                        Pause-ForUser
                        continue
                    }
                }
                else {
                    $csvPath = $inputPath
                }
                
                # Process the CSV file
                try {
                    $packages = Import-Csv -Path $csvPath -ErrorAction Stop | ForEach-Object {
                        [PSCustomObject]@{
                            Name      = $_.Name
                            Id        = $_.Id
                            Version   = $_.Version
                            Available = $_.Available
                            Source    = $_.Source
                            Selected  = $true
                            RawLine   = "$($_.Name.PadRight(40).Substring(0, [Math]::Min(40, $_.Name.Length))) $($_.Id.PadRight(30).Substring(0, [Math]::Min(30, $_.Id.Length))) $($_.Available.PadRight(15).Substring(0, [Math]::Min(15, $_.Available.Length))) $($_.Source)"
                        }
                    }
                    
                    if ($packages.Count -gt 0) {
                        $downloadDir = Get-DownloadDirectory
                        if ($downloadDir) {
                            Download-OfflineInstallers -Packages $packages -BaseDownloadDirectory $downloadDir
                        }
                    }
                    else {
                        Write-Host "No valid package information found in the CSV file." -ForegroundColor Yellow
                    }
                
                }
                catch {
                    Write-Host "Error processing CSV file: $_" -ForegroundColor Red
                    Pause-ForUser
                }
            }
            '8' {
                # Import and install from CSV
                Write-Host "`n=== Import and install updates from CSV ===" -ForegroundColor Yellow
                $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
                
                # Handle directory input
                if (Test-Path $inputPath -PathType Container) {
                    $csvFiles = @(Get-ChildItem -Path $inputPath -Filter "*.csv" -File | Select-Object -ExpandProperty FullName)
                    
                    if ($csvFiles.Count -eq 0) {
                        Write-Host "No CSV files found in directory: $inputPath" -ForegroundColor Red
                        Pause-ForUser
                        continue
                    }
                    elseif ($csvFiles.Count -eq 1) {
                        $csvPath = $csvFiles[0]
                        Write-Host "Using CSV file: $csvPath" -ForegroundColor Cyan
                    }
                    else {
                        Write-Host "`nMultiple CSV files found. Please select one:" -ForegroundColor Yellow
                        for ($i = 0; $i -lt $csvFiles.Count; $i++) {
                            Write-Host "$($i + 1). $($csvFiles[$i])" -ForegroundColor Cyan
                        }
                        
                        $selectedIndex = Read-Host "`nEnter the number of the file to use"
                        if ([int]::TryParse($selectedIndex, [ref]$null) -and [int]$selectedIndex -ge 1 -and [int]$selectedIndex -le $csvFiles.Count) {
                            $csvPath = $csvFiles[[int]$selectedIndex - 1]
                            Write-Host "Using CSV file: $csvPath" -ForegroundColor Cyan
                        }
                        else {
                            Write-Host "Invalid selection. Please try again." -ForegroundColor Red
                            Pause-ForUser
                            continue
                        }
                    }
                }
                # Handle single file input
                elseif (Test-Path $inputPath -PathType Leaf) {
                    if ($inputPath -notlike '*.csv') {
                        Write-Host "The specified file is not a CSV file." -ForegroundColor Yellow
                        Pause-ForUser
                        continue
                    }
                    $csvPath = $inputPath
                }
                else {
                    Write-Host "The specified path does not exist or is not accessible: $inputPath" -ForegroundColor Red
                    Pause-ForUser
                    continue
                }
                
                # Process the CSV file
                try {
                    $packages = Import-Csv -Path $csvPath -ErrorAction Stop
                    $installCount = 0
                    
                    foreach ($pkg in $packages) {
                        # Skip if the row doesn't have the required properties
                        if (-not $pkg.Name -or -not $pkg.Available) {
                            Write-Host "Skipping invalid package entry in CSV" -ForegroundColor Yellow
                            continue
                        }
                        
                        # Find the installer in the download directory
                        $downloadDir = Get-DownloadDirectory
                        $installer = $null
                        
                        # Try different search patterns
                        $searchPatterns = @(
                            # Try with package ID and version (e.g., JGraph.Draw*28.1.2*)
                            "$($pkg.Id)*$($pkg.Available)*",
                            # Try with package name and version (e.g., draw.io*28.1.2*)
                            "$($pkg.Name)*$($pkg.Available)*",
                            # Try with just package ID (e.g., JGraph.Draw*)
                            "$($pkg.Id)*",
                            # Try with just package name (e.g., draw.io*)
                            "$($pkg.Name)*",
                            # Try with first word of name and version (e.g., draw*28.1.2*)
                            "$($pkg.Name.Split()[0])*$($pkg.Version)*"
                        )
                        
                        # Also try specific known patterns for common packages
                        if ($pkg.Id -eq 'JGraph.Draw') {
                            $searchPatterns += @(
                                "draw.io_$($pkg.Version)_*",
                                "draw.io*$($pkg.Version.Replace('.','\.'))*$($pkg.Available.Replace('.','\.'))*",
                                "draw.io*$($pkg.Available.Replace('.','\.'))*"
                            )
                        }
                        
                        # First try exact matches using the search patterns
                        $installer = $null
                        foreach ($pattern in $searchPatterns) {
                            try {
                                $installer = Get-ChildItem -Path $downloadDir -Filter $pattern -Recurse -ErrorAction Stop | 
                                Where-Object { $_.Extension -match '\.(exe|msi|msix|appxbundle)$' } | 
                                Sort-Object LastWriteTime -Descending | 
                                Select-Object -First 1
                                
                                if ($installer) { 
                                    Write-Host "Found installer: $($installer.FullName)" -ForegroundColor Green
                                    break 
                                }
                            }
                            catch {
                                # Silently continue to next pattern if there's an error
                                continue
                            }
                        }
                        
                        # If no exact match found, try a more relaxed search
                        if (-not $installer) {
                            $searchTerms = @(
                                $pkg.Id,
                                $pkg.Name,
                                $pkg.Name.Split()[0]
                            ) | Where-Object { $_ } | Select-Object -Unique
                            
                            foreach ($term in $searchTerms) {
                                $installer = Get-ChildItem -Path $downloadDir -Filter "*$term*" -Recurse -ErrorAction SilentlyContinue | 
                                Where-Object { $_.Extension -match '\.(exe|msi|msix|appxbundle)$' } | 
                                Sort-Object LastWriteTime -Descending | 
                                Select-Object -First 1
                                
                                if ($installer) { 
                                    Write-Host "Found installer (relaxed search): $($installer.FullName)" -ForegroundColor Green
                                    break 
                                }
                            }
                        }
                        
                        if (-not $installer) {
                            Write-Host "`nDebug - Could not find installer for: $($pkg.Name) $($pkg.Version) -> $($pkg.Available)" -ForegroundColor DarkGray
                            Write-Host "Searched in: $downloadDir" -ForegroundColor DarkGray
                            Write-Host "Tried patterns:" -ForegroundColor DarkGray
                            $searchPatterns | ForEach-Object { Write-Host "- $_" -ForegroundColor DarkGray }
                            continue
                        }
                        
                        # Install the package if we found an installer
                        Write-Host "`nInstalling $($pkg.Name) $($pkg.Available)..." -ForegroundColor Cyan
                        try {
                            $installerPath = $installer.FullName
                            $installerType = if ($installer.Extension -eq '.msi') { 'msi' } 
                            elseif ($installer.Extension -eq '.exe') { 'exe' }
                            else { 'unknown' }

                            # Check if we're running as admin
                            $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

                            # Initialize process parameters
                            $processArgs = @{
                                Wait = $true
                                PassThru = $true
                                ErrorAction = 'Stop'
                                WorkingDirectory = $installer.DirectoryName
                            }

                            # Configure arguments based on installer type
                            switch ($installerType) {
                                'msi' {
                                    $processArgs.FilePath = 'msiexec.exe'
                                    $processArgs.ArgumentList = @("/i", "`"$installerPath`"", "/qn", "/norestart")
                                    
                                    # MSI always requires elevation
                                    if (-not $isAdmin) {
                                        $processArgs.Verb = 'RunAs'
                                    } else {
                                        $processArgs.NoNewWindow = $true
                                    }
                                }
                                'exe' {
                                    $processArgs.FilePath = $installerPath
                                    $processArgs.ArgumentList = @("/S")
                                    # Don't force elevation for EXE, let the installer request it if needed
                                    if (-not $isAdmin) {
                                        $processArgs.Verb = 'RunAs'
                                    } else {
                                        $processArgs.NoNewWindow = $true
                                    }
                                }
                                default {
                                    $processArgs.FilePath = $installerPath
                                    $processArgs.ArgumentList = @()
                                    # Try with elevation for unknown types
                                    if (-not $isAdmin) {
                                        $processArgs.Verb = 'RunAs'
                                    } else {
                                        $processArgs.NoNewWindow = $true
                                    }
                                }
                            }

                            try {
                                Write-Host "Running: $($processArgs.FilePath) $($processArgs.ArgumentList -join ' ')" -ForegroundColor Gray
                                $process = Start-Process @processArgs
                                $exitCode = $process.ExitCode

                                if ($exitCode -eq 0 -or $exitCode -eq 3010) {
                                    Write-Host "Successfully installed $($pkg.Name)" -ForegroundColor Green
                                    if ($exitCode -eq 3010) {
                                        Write-Host "A reboot is required to complete the installation." -ForegroundColor Yellow
                                    }
                                    $installCount++
                                } else {
                                    Write-Host "Installation failed with exit code: $exitCode" -ForegroundColor Red
                                }
                            }
                            catch [System.ComponentModel.Win32Exception] {
                                if ($_.Exception.NativeErrorCode -eq 740) {
                                    Write-Host "Installation requires elevation. Please run this script as Administrator." -ForegroundColor Red
                                } else {
                                    throw $_
                                }
                            }
                        }
                        catch {
                            Write-Host "Error installing $($pkg.Name): $_" -ForegroundColor Red
                            if ($_.Exception.InnerException) {
                                Write-Host "Inner exception: $($_.Exception.InnerException.Message)" -ForegroundColor Red
                            }
                            View-Logs
                            Pause-ForUser
                            continue
                        }
                    }
                }
                catch {
                    Write-Host "Error processing CSV file: $_" -ForegroundColor Red
                    Pause-ForUser
                }
            }
            '9' {
                # View logs
                View-Logs
                Pause-ForUser
            }
            default {
                if ($selection -ne '0') {
                    Write-Host "`nInvalid selection, please try again." -ForegroundColor Red
                }
            }
        }
    } while ($running)
    
    Write-Host "`nThank you for using Winget Upgrade Helper!" -ForegroundColor Green
}
catch {
    Write-Host "`nAn error occurred: $_" -ForegroundColor Red
    if ($_.Exception.InnerException) {
        Write-Host "Inner exception: $($_.Exception.InnerException.Message)" -ForegroundColor Red
    }
    Pause-ForUser
    exit 1
}