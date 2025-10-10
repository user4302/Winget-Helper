# Winget Upgrade Helper
# A comprehensive tool for managing winget package updates and installations

# Set error action preference
$ErrorActionPreference = 'Stop'

# Import helper functions
$scriptPath = $PSScriptRoot
$helperPath = Join-Path -Path $scriptPath -ChildPath 'app\Functions\Helpers'
if (Test-Path $helperPath) {
    Get-ChildItem -Path $helperPath -Filter '*.ps1' | ForEach-Object {
        try {
            . $_.FullName
            Write-Verbose "Imported helper: $($_.Name)"
        } catch {
            Write-Warning "Failed to import $($_.Name): $_"
        }
    }
}

# Initialize environment (install PowerShellGet if needed)
try {
    if (-not (Initialize-Environment)) {
        Write-Warning "Failed to initialize environment. Some features may not work correctly."
    }
} catch {
    Write-Warning "Error during environment initialization: $_"
}

# Global variables
$script:isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)
$script:wingetPath = Get-Command winget -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
$script:logDir = Join-Path (Get-Location) "logs"
$script:logFile = Join-Path $script:logDir "winget-helper_$(Get-Date -Format 'yyyyMMdd').log"
# Ensure log directory exists
if (-not (Test-Path -Path $script:logDir)) {
    $null = New-Item -Path $script:logDir -ItemType Directory -Force
}

# Function to write log messages
function Write-Log {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        
        [Parameter(Mandatory = $false)]
        [ValidateSet('INFO', 'WARNING', 'ERROR', 'DEBUG', 'VERBOSE')]
        [string]$Level = 'INFO',
        
        [Parameter(Mandatory = $false)]
        [switch]$NoConsoleOutput
    )
    
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $logMessage = "[$timestamp] [$Level] $Message"
    
    # Add to log file
    try {
        Add-Content -Path $script:logFile -Value $logMessage -ErrorAction Stop
    }
    catch {
        # If we can't write to the log file, try to create it
        try {
            $null = New-Item -Path $script:logFile -ItemType File -Force
            Add-Content -Path $script:logFile -Value $logMessage -ErrorAction Stop
        }
        catch {
            # If we still can't write to the log file, write to the console
            Write-Host "[ERROR] Failed to write to log file: $_" -ForegroundColor Red
            $NoConsoleOutput = $false
        }
    }
    
    # Write to console based on level if not suppressed
    if (-not $NoConsoleOutput) {
        switch ($Level) {
            'ERROR' { Write-Host $logMessage -ForegroundColor Red }
            'WARNING' { Write-Host $logMessage -ForegroundColor Yellow }
            'INFO' { Write-Host $logMessage -ForegroundColor White }
            'DEBUG' { Write-Host $logMessage -ForegroundColor Gray }
            'VERBOSE' { Write-Host $logMessage -ForegroundColor DarkGray }
            default { Write-Host $logMessage }
        }
    }
    
    # Also write to verbose stream if enabled
    if ($VerbosePreference -ne 'SilentlyContinue' -and $Level -eq 'VERBOSE') {
        Write-Verbose $Message
    }
    
    # Also write to debug stream if enabled
    if ($DebugPreference -ne 'SilentlyContinue' -and $Level -eq 'DEBUG') {
        Write-Debug $Message
    }
}

# Function to clear old log files
function Clear-OldLogs {
    [CmdletBinding()]
    param(
        [int]$DaysToKeep = 30
    )
    
    try {
        $cutoffDate = (Get-Date).AddDays(-$DaysToKeep)
        $oldLogs = Get-ChildItem -Path $script:logDir -Filter "winget-helper_*.log" | 
        Where-Object { $_.LastWriteTime -lt $cutoffDate }
        
        if ($oldLogs.Count -gt 0) {
            Write-Log "Cleaning up $($oldLogs.Count) log files older than $DaysToKeep days" -Level INFO
            $oldLogs | Remove-Item -Force -ErrorAction SilentlyContinue
        }
    }
    catch {
        Write-Log "Error cleaning up old log files: $_" -Level ERROR
    }
}

# Initialize logging after all functions are defined
Write-Log "=== Winget Upgrade Helper Started ===" -Level INFO
Write-Log "Script started at $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -Level INFO
Write-Log "Running as admin: $($script:isAdmin)" -Level INFO
Write-Log "Winget path: $($script:wingetPath)" -Level DEBUG

# Clean up old logs (keep last 30 days by default)
Clear-OldLogs -DaysToKeep 30

# Function to view logs
function Invoke-ViewLogs {
    Write-Host "`n=== View Logs ===" -ForegroundColor Yellow
    
    if (-not (Test-Path -Path $script:logDir)) {
        Write-Host "No logs directory found." -ForegroundColor Yellow
        return
    }
    
    # Get all log files, sorted by last write time (newest first)
    $logFiles = Get-ChildItem -Path $script:logDir -Filter "winget-helper_*.log" | 
    Sort-Object LastWriteTime -Descending | 
    Select-Object Name, LastWriteTime, @{Name = "SizeMB"; Expression = { "{0:N2}" -f ($_.Length / 1MB) } }
    if ($logFiles.Count -eq 0) {
        Write-Host "No log files found in $($script:logDir)" -ForegroundColor Yellow
        return
    }
    
    # Display the 10 most recent log files with line numbers
    Write-Host "`nRecent log files (showing 10 most recent):" -ForegroundColor Cyan
    $i = 1
    $logFiles | Select-Object -First 10 | ForEach-Object {
        Write-Host ("{0,2}. {1,-30} {2,-20} {3,6}MB" -f $i, $_.Name, ($_.LastWriteTime.ToString('dd-MMM-yy hh:mm:ss tt')), $_.SizeMB)
        $i++
    }
    
    # Let the user select a log file to view
    $selection = Read-Host "`nEnter the number of the log file to view (1-10), 'all' to view all logs, or press Enter to cancel"
    
    if ([string]::IsNullOrEmpty($selection) -or $selection.Trim() -eq '') {
        Write-Host "Operation cancelled by user." -ForegroundColor Yellow
        return
    }
    
    if ($selection -eq 'all') {
        $selectedFiles = $logFiles
    }
    elseif ([int]::TryParse($selection, [ref]$null) -and [int]$selection -ge 1 -and [int]$selection -le 10) {
        $selectedFiles = $logFiles | Select-Object -First $selection | Select-Object -Last 1
    }
    else {
        Write-Host "Invalid selection. Please enter a number between 1 and 10, 'all', or press Enter to cancel." -ForegroundColor Red
        return
    }
    
    # View the selected log files
    foreach ($logFile in $selectedFiles) {
        $logPath = Join-Path -Path $script:logDir -ChildPath $logFile.Name
        
        Write-Host "`nViewing log: $($logFile.Name) (Last Modified: $($logFile.LastWriteTime))" -ForegroundColor Cyan
        Write-Host "----------------------------------------------------------------------------------------" -ForegroundColor Cyan
        
        # Display the last 50 lines of the log file with paging
        try {
            Get-Content -Path $logPath -Tail 50 | ForEach-Object {
                if ($_ -match '\\[ERROR\\]') {
                    Write-Host $_ -ForegroundColor Red
                }
                elseif ($_ -match '\\[WARNING\\]') {
                    Write-Host $_ -ForegroundColor Yellow
                }
                elseif ($_ -match '\\[INFO\\]') {
                    Write-Host $_ -ForegroundColor White
                }
                elseif ($_ -match '\\[DEBUG\\]|\\[VERBOSE\\]') {
                    Write-Host $_ -ForegroundColor Gray
                }
                else {
                    Write-Host $_
                }
            }
        }
        catch {
            Write-Host "Error reading log file: $_" -ForegroundColor Red
        }
        
        Write-Host "`nEnd of log: $($logFile.Name)" -ForegroundColor Cyan
        
        # Ask if user wants to see more of this log file
        if ((Read-Host "`nShow full log? (Y/N)") -eq 'Y') {
            try {
                Get-Content -Path $logPath | ForEach-Object {
                    if ($_ -match '\\[ERROR\\]') {
                        Write-Host $_ -ForegroundColor Red
                    }
                    elseif ($_ -match '\\[WARNING\\]') {
                        Write-Host $_ -ForegroundColor Yellow
                    }
                    elseif ($_ -match '\\[INFO\\]') {
                        Write-Host $_ -ForegroundColor White
                    }
                    elseif ($_ -match '\\[DEBUG\\]|\\[VERBOSE\\]') {
                        Write-Host $_ -ForegroundColor Gray
                    }
                    else {
                        Write-Host $_
                    }
                } | Out-Host -Paging
            }
            catch {
                Write-Host "Error reading log file: $_" -ForegroundColor Red
            }
        }
    }
}

# Initialize logging
Write-Log "=== Winget Upgrade Helper Started ===" -Level INFO
Write-Log "Script started at $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -Level INFO
Write-Log "Running as admin: $($script:isAdmin)" -Level INFO
Write-Log "Winget path: $($script:wingetPath)" -Level DEBUG

# Clean up old logs (keep last 30 days by default)
Clear-OldLogs -DaysToKeep 30

# Initialize default download directory after the function is defined
function Get-DownloadsFolder {
    # Get the actual Downloads folder path
    try {
        return (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
    }
    catch {
        # Fallback if COM object fails
        return [System.Environment]::GetFolderPath('UserProfile') + '\Downloads'
    }
}

$script:defaultDownloadDir = Join-Path -Path (Get-DownloadsFolder) -ChildPath 'winget'

#region Helper Functions


function Test-IsAdmin {
    return $script:isAdmin
}

function Test-WingetAvailable {
    return [bool]$script:wingetPath
}

function Pause-ForUser {
    Write-Log "Pausing for user input" -Level DEBUG
    Write-Host "`nPress any key to continue..."
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    Write-Log "User continued" -Level DEBUG
}

#endregion

#region Core Package Management Functions

function Get-AvailableUpdates {
    [CmdletBinding()]
    param()
    
    # Show loading message
    Write-Host "`n=== Loading available updates... Please wait... ===" -ForegroundColor Yellow
    
    try {
        Write-Host "Using direct winget command..." -ForegroundColor Cyan
        
        # First, try with JSON output if available (winget 1.2+)
        try {
            $output = & $script:wingetPath upgrade --include-unknown --accept-source-agreements 2>$null
            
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
                        # RawLine   = "$($pkg.Name) $($pkg.Id) $($pkg.InstalledVersion) $($pkg.AvailableVersion) $($pkg.Source)"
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
        $output = & $script:wingetPath upgrade --include-unknown --accept-source-agreements 2>&1 | Out-String
        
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
                        # RawLine   = $trimmed
                    }
                }
            }
        }
        
        # If no updates found, try alternative methods
        if ($updates.Count -eq 0) {
            Write-Host "No updates found with standard command, trying alternative method..." -ForegroundColor Yellow
            $output = & $script:wingetPath list --upgrade-available --include-unknown --accept-source-agreements 2>&1 | Out-String
            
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
                            # RawLine   = $trimmed
                        }
                    }
                }
            }
        }
        
        # If still no updates, check if there are any installed packages
        if ($updates.Count -eq 0) {
            Write-Host "No updates found. Checking for installed packages..." -ForegroundColor Yellow
            $installed = & $script:wingetPath list --accept-source-agreements 2>&1 | Out-String
            
            if (-not [string]::IsNullOrWhiteSpace($installed) -and $installed -notmatch 'No installed package found') {
                Write-Host "Found installed packages but no updates available." -ForegroundColor Green
            }
            else {
                Write-Host "No installed packages found." -ForegroundColor Yellow
            }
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
        Write-Host "- $($pkg.Name) [$($pkg.Source)] $($pkg.AvailableVersion)" -ForegroundColor White
    }
    
    $confirmation = Read-Host "`nProceed with installation? (Y/N)"
    if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
        Write-Host "Installation cancelled." -ForegroundColor Yellow
        return
    }
    
    $successCount = 0
    $failCount = 0
    
    foreach ($pkg in $Packages) {
        $packageId = $pkg.ID
        $packageVersion = $pkg.AvailableVersion
        $packageName = $pkg.Name
        
        Write-Host "`nInstalling $packageName (v$packageVersion)..." -ForegroundColor Cyan
        
        try {
            # Build the winget install command
            $installArgs = @(
                "install",
                "--id", $packageId,
                "--exact",
                "--accept-package-agreements",
                "--accept-source-agreements"
            )
            
            if ($packageVersion) {
                $installArgs += "--version", $packageVersion
            }
            
            Write-Host "Running: winget $($installArgs -join ' ')" -ForegroundColor DarkGray
            
            # Start the winget process
            $process = Start-Process -FilePath "winget" -ArgumentList $installArgs -NoNewWindow -PassThru -Wait
            
            if ($process.ExitCode -eq 0) {
                Write-Host "Successfully installed $packageName" -ForegroundColor Green
                $successCount++
            }
            else {
                Write-Host "Failed to install $packageName (Exit code: $($process.ExitCode))" -ForegroundColor Red
                $failCount++
            }
        }
        catch {
            Write-Host "Error installing $packageName : $_" -ForegroundColor Red
            $failCount++
        }
    }
    
    # Show summary
    Write-Host "`nInstallation Summary:" -ForegroundColor Cyan
    Write-Host "- Successfully installed: $successCount" -ForegroundColor Green
    if ($failCount -gt 0) {
        Write-Host "- Failed to install: $failCount" -ForegroundColor Red
    }
}

#endregion

#region Helper Functions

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

#endregion

#region Core Package Management Functions

function Invoke-ListAvailableUpdates {
    $updates = Get-AvailableUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available." -ForegroundColor Green
        return
    }
    
    $updates | Format-Table -AutoSize
    return $updates
}

function Invoke-InstallSpecificUpdates {
    $updates = Get-AvailableUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to install." -ForegroundColor Yellow
        return
    }
    
    $selected = $updates | Out-GridView -Title "Select packages to install" -PassThru
    if ($selected -and $selected.Count -gt 0) {
        Install-SelectedPackages -Packages $selected
    }
}

function Invoke-InstallAllUpdates {
    $updates = Get-AvailableUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to install." -ForegroundColor Yellow
        return
    }
    
    $confirmation = Read-Host "Are you sure you want to install all $($updates.Count) available updates? (Y/N)"
    if ($confirmation -eq 'Y' -or $confirmation -eq 'y') {
        Install-SelectedPackages -Packages $updates
    }
}

function Invoke-DownloadUsingCsv {
    Write-Host "`n=== Download Updates Using CSV ===" -ForegroundColor Yellow
    
    # Prompt for CSV file or directory
    $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
    
    if ([string]::IsNullOrWhiteSpace($inputPath)) {
        Write-Host "No path provided. Operation cancelled." -ForegroundColor Yellow
        return
    }
    
    # Handle directory input
    if (Test-Path $inputPath -PathType Container) {
        $csvFiles = @(Get-ChildItem -Path $inputPath -Filter "*.csv" -File | Select-Object -ExpandProperty FullName)
        
        if ($csvFiles.Count -eq 0) {
            Write-Host "No CSV files found in directory: $inputPath" -ForegroundColor Red
            return
        }
        
        if ($csvFiles.Count -eq 1) {
            $csvPath = $csvFiles[0]
            Write-Host "Using CSV file: $csvPath" -ForegroundColor Cyan
        }
        else {
            Write-Host "`nMultiple CSV files found. Please select one:" -ForegroundColor Yellow
            for ($i = 0; $i -lt $csvFiles.Count; $i++) {
                Write-Host "$($i + 1). $($csvFiles[$i])" -ForegroundColor Cyan
            }
            
            $selectedIndex = Read-Host "`nEnter the number of the file to use"
            if (-not [int]::TryParse($selectedIndex, [ref]$null) -or 
                [int]$selectedIndex -lt 1 -or 
                [int]$selectedIndex -gt $csvFiles.Count) {
                Write-Host "Invalid selection. Operation cancelled." -ForegroundColor Red
                return
            }
            
            $csvPath = $csvFiles[[int]$selectedIndex - 1]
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
            }
        }
        
        if ($packages.Count -eq 0) {
            Write-Host "No valid package information found in the CSV file." -ForegroundColor Yellow
            return
        }
        
        Write-Host "`nFound $($packages.Count) packages in the CSV file." -ForegroundColor Green
        
        # Show package list before downloading
        $packages | Format-Table Name, Id, Available -AutoSize
        
        $confirmation = Read-Host "`nDo you want to download these packages? (Y/N)"
        if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
            Write-Host "Download cancelled by user." -ForegroundColor Yellow
            return
        }
        
        $downloadDir = Get-DownloadDirectory
        if ($downloadDir) {
            Download-OfflineInstallers -Packages $packages -BaseDownloadDirectory $downloadDir
        }
    }
    catch {
        Write-Host "Error processing CSV file: $_" -ForegroundColor Red
        if ($_.Exception -match "does not exist") {
            Write-Host "The specified file or directory does not exist." -ForegroundColor Red
        }
    }
}

function Invoke-InstallFromCsv {
    Write-Host "`n=== Install Updates from CSV ===" -ForegroundColor Yellow
    
    # Check if ConsoleGuiTools is available
    $guiToolsAvailable = Test-ConsoleGuiTools
    
    # Prompt for CSV file or directory
    $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
    
    if ([string]::IsNullOrWhiteSpace($inputPath)) {
        Write-Host "No path provided. Operation cancelled." -ForegroundColor Yellow
        return
    }
    
    # Handle directory input
    $csvPath = $null
    if (Test-Path $inputPath -PathType Container) {
        $csvFiles = @(Get-ChildItem -Path $inputPath -Filter "*.csv" -File | Select-Object -ExpandProperty FullName)
        
        if ($csvFiles.Count -eq 0) {
            Write-Host "No CSV files found in directory: $inputPath" -ForegroundColor Red
            return
        }
        
        if ($csvFiles.Count -eq 1) {
            $csvPath = $csvFiles[0]
            Write-Host "Using CSV file: $csvPath" -ForegroundColor Cyan
        }
        else {
            Write-Host "`nMultiple CSV files found. Please select one:" -ForegroundColor Yellow
            for ($i = 0; $i -lt $csvFiles.Count; $i++) {
                Write-Host "$($i + 1). $($csvFiles[$i])" -ForegroundColor Cyan
            }
            
            $selectedIndex = Read-Host "`nEnter the number of the file to use"
            if (-not [int]::TryParse($selectedIndex, [ref]$null) -or 
                [int]$selectedIndex -lt 1 -or 
                [int]$selectedIndex -gt $csvFiles.Count) {
                Write-Host "Invalid selection. Operation cancelled." -ForegroundColor Red
                return
            }
            
            $csvPath = $csvFiles[[int]$selectedIndex - 1]
        }
    }
    else {
        $csvPath = $inputPath
    }
    
    # Process the CSV file
    try {
        Write-Host "`nReading packages from CSV file: $csvPath" -ForegroundColor Cyan
        $packages = Import-Csv -Path $csvPath -ErrorAction Stop | ForEach-Object {
            [PSCustomObject]@{
                Name             = $_.Name
                Id               = $_.Id
                Version          = $_.Version
                Available        = $_.Available
                AvailableVersion = $_.Available  # For compatibility with Install-SelectedPackages
                Source           = $_.Source
                Selected         = $false
            }
        }
        
        if ($packages.Count -eq 0) {
            Write-Host "No valid package information found in the CSV file." -ForegroundColor Yellow
            return
        }
        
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
                Name = "Current"; 
                Expression = { $_.Version }
            },
            @{
                Name = "Available"; 
                Expression = { $_.Available }
            } |
            Out-ConsoleGridView -Title "Select packages to install (Space to select, Enter to confirm)" -OutputMode Multiple
            
            if ($selected -and $selected.Count -gt 0) {
                # Get the selected packages by ID
                $selectedIds = $selected | ForEach-Object { $_.ID }
                $selectedPackages = $packages | Where-Object { $_.Id -in $selectedIds } | ForEach-Object {
                    $_.Selected = $true
                    $_
                }
            }
        } else {
            # Fallback to basic selection
            Write-Host "`nFound $($packages.Count) packages in the CSV file:" -ForegroundColor Green
            $i = 1
            $packages | ForEach-Object {
                Write-Host "$i. $($_.Name) [$($_.Id)] ($($_.Version) -> $($_.Available))" -ForegroundColor Cyan
                $i++
            }
            Write-Host "0. Cancel" -ForegroundColor Yellow

            $selection = Read-Host "`nEnter the numbers of the packages to install (comma-separated) or press Enter to cancel"
            
            if (-not [string]::IsNullOrWhiteSpace($selection)) {
                $indices = $selection -split ',' | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $packages.Count }
                $selectedPackages = $indices | ForEach-Object { 
                    $packages[$_].Selected = $true
                    $packages[$_]
                }
            }
        }
        
        if ($selectedPackages.Count -gt 0) {
            Write-Host "`nSelected $($selectedPackages.Count) packages for installation:" -ForegroundColor Green
            $selectedPackages | Format-Table Name, Id, Available -AutoSize
            
            $confirmation = Read-Host "`nDo you want to install these packages? (Y/N)"
            if ($confirmation -eq 'Y' -or $confirmation -eq 'y') {
                # Call the existing Install-SelectedPackages function with selected packages
                Install-SelectedPackages -Packages $selectedPackages
            } else {
                Write-Host "Installation cancelled by user." -ForegroundColor Yellow
            }
        } else {
            Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "Error processing CSV file: $_" -ForegroundColor Red
        if ($_.Exception -match "does not exist") {
            Write-Host "The specified file or directory does not exist." -ForegroundColor Red
        }
    }
}

function Invoke-ExportUpdatesToCsv {
    Write-Host "`n=== Export Updates to CSV ===" -ForegroundColor Yellow
    $updates = Get-AvailableUpdates
    
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to export." -ForegroundColor Yellow
        return
    }
    
    # Get Downloads folder path
    try {
        $downloadsPath = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
    }
    catch {
        # Fallback if COM object fails
        $downloadsPath = [System.Environment]::GetFolderPath('UserProfile') + '\Downloads'
    }
    
    $wingetFolder = Join-Path $downloadsPath "Winget"
    
    # Create Winget folder if it doesn't exist
    if (-not (Test-Path $wingetFolder)) {
        try {
            New-Item -ItemType Directory -Path $wingetFolder -Force | Out-Null
            Write-Host "Created directory: $wingetFolder" -ForegroundColor Green
        }
        catch {
            Write-Host "Failed to create directory: $_" -ForegroundColor Red
            return
        }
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

function Invoke-SearchAndDownloadPackage {
    # Get search term from user
    $searchTerm = Read-Host "`nEnter package name or part of name to search"
    
    if ([string]::IsNullOrWhiteSpace($searchTerm)) {
        Write-Host "Search term cannot be empty." -ForegroundColor Red
        return
    }
    
    Write-Host "`nSearching for '$searchTerm'..." -ForegroundColor Cyan
    
    try {
        # Run winget search command with JSON output if available
        $useJson = $true
        try {
            $searchOutput = & $script:wingetPath search $searchTerm --accept-source-agreements 2>$null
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
            $searchOutput = & $script:wingetPath search $searchTerm --accept-source-agreements 2>&1 | Out-String
            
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
            }
        }
        
        # Let user select packages using Out-GridView
        Write-Host "`nSearch Results for '$searchTerm':" -ForegroundColor Green
        $selectedPackages = $packageObjects | Out-GridView -Title "Select packages to download" -PassThru
        
        if ($selectedPackages -and $selectedPackages.Count -gt 0) {
            # Get download directory
            $downloadDir = Get-DownloadDirectory
            if ($downloadDir) {
                # Use existing download function
                $formattedPackages = $selectedPackages | ForEach-Object {
                    [PSCustomObject]@{
                        Id        = $_.Id.Trim()
                        Name      = $_.Name.Trim()
                        Version   = $_.Version.Trim()
                        Available = $_.Available.Trim()
                        Source    = $_.Source.Trim()
                        Selected  = $false
                    }
                }
                
                Download-OfflineInstallers -Packages $formattedPackages -BaseDownloadDirectory $downloadDir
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
    }
}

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
            $process = Start-Process -FilePath $script:wingetPath -ArgumentList $wingetArgs -NoNewWindow -PassThru -Wait
            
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

#endregion

#region Menu Action Functions

function Install-OfflinePackages {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$CsvPath
    )

    # Resolve the path in case it's relative or contains environment variables
    $resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CsvPath)
    
    # If the path is a directory, look for a CSV file in it
    if (Test-Path -Path $resolvedPath -PathType Container) {
        $csvFiles = Get-ChildItem -Path $resolvedPath -Filter "*.csv" -File
        if ($csvFiles.Count -eq 0) {
            Write-Host "No CSV files found in directory: $resolvedPath" -ForegroundColor Red
            return $false
        }
        $resolvedPath = $csvFiles[0].FullName
        Write-Host "Using CSV file: $resolvedPath" -ForegroundColor Cyan
    }
    # If the path is not a file either, error out
    elseif (-not (Test-Path -Path $resolvedPath -PathType Leaf)) {
        Write-Host "CSV file not found: $resolvedPath" -ForegroundColor Red
        return $false
    }
    
    $csvDirectory = [System.IO.Path]::GetDirectoryName($resolvedPath)

    try {
        Write-Host "Reading packages from: $resolvedPath" -ForegroundColor Cyan
        $packages = Import-Csv -Path $resolvedPath -ErrorAction Stop
        
        # Check if the CSV has the required columns (winget export format)
        $requiredColumns = @('Name', 'Id', 'Version')
        $csvColumns = ($packages | Get-Member -MemberType NoteProperty).Name
        
        $missingColumns = $requiredColumns | Where-Object { $_ -notin $csvColumns }
        if ($missingColumns) {
            Write-Host "CSV file is missing required columns: $($missingColumns -join ', ')" -ForegroundColor Red
            Write-Host "Expected CSV format: Name, Id, Version, and other winget export fields" -ForegroundColor Yellow
            return $false
        }
    }
    catch {
        Write-Host "Error reading CSV file: $($_.Exception.Message)" -ForegroundColor Red
        if ($_.Exception -is [System.IO.IOException] -and $_.Exception.Message -like '*used by another process*') {
            Write-Host "The file might be open in another program. Please close it and try again." -ForegroundColor Yellow
        }
        return $false
    }

    if ($packages.Count -eq 0) {
        Write-Host "No packages found in CSV file." -ForegroundColor Yellow
        return $false
    }

    Write-Host "`n=== Offline Package Installation ===" -ForegroundColor Cyan
    Write-Host "Found $($packages.Count) packages in the CSV file." -ForegroundColor White
    
    # Show a preview of packages
    $packages | Select-Object -First 5 | Format-Table -Property Name, Id, Version -AutoSize
    if ($packages.Count -gt 5) {
        Write-Host "... and $($packages.Count - 5) more packages" -ForegroundColor Gray
    }

    $confirm = Read-Host "`nDo you want to proceed with the installation? (Y/N)"
    if ($confirm -ne 'Y' -and $confirm -ne 'y') {
        Write-Host "Installation cancelled by user." -ForegroundColor Yellow
        return $false
    }

    $successCount = 0
    $failedCount = 0
    $processedPackages = @()

    foreach ($pkg in $packages) {
        $pkgId = $pkg.Id
        $pkgName = $pkg.Name
        $pkgVersion = $pkg.Version
        
        # Skip if we've already processed this package
        if ($processedPackages -contains $pkgId) {
            Write-Host "`nSkipping duplicate package: $pkgName ($pkgId)" -ForegroundColor Yellow
            continue
        }
        $processedPackages += $pkgId
        
        # Look for installer in the expected directory structure
        $pkgDir = Join-Path $csvDirectory $pkgId
        if (-not (Test-Path -Path $pkgDir -PathType Container)) {
            Write-Host "`nSkipping $pkgName - Package directory not found: $pkgDir" -ForegroundColor Yellow
            $failedCount++
            continue
        }
        
        # Look for installer files in the package directory (excluding manifest files)
        $installerFiles = Get-ChildItem -Path $pkgDir -File | 
        Where-Object { $_.Extension -notin @('.yaml', '.json', '.manifest', '.msix', '.appx', '.msixbundle', '.appxbundle') }
        
        if ($installerFiles.Count -eq 0) {
            Write-Host "`nSkipping $pkgName - No installer files found in: $pkgDir" -ForegroundColor Yellow
            $failedCount++
            continue
        }
        
        # Take the first installer file found
        $installerPath = $installerFiles[0].FullName
        $installerName = $installerFiles[0].Name
        $extension = [System.IO.Path]::GetExtension($installerPath).ToLower().TrimStart('.')
        
        # Special case for NSIS installers (nullsoft)
        if ($installerName -match 'nullsoft') {
            $installerType = 'nullsoft'
        }
        # Special case for Inno Setup installers
        elseif ($installerName -match 'inno' -or $installerName -match '^setup_') {
            $installerType = 'inno'
        }
        # Special case for WiX installers
        elseif ($installerName -match 'wix' -or $extension -eq 'msi') {
            $installerType = 'wix'
        }
        else {
            $installerType = $extension
        }

        Write-Host "`nInstalling $pkgName ($installerName) [$installerType]..." -ForegroundColor Cyan

        try {
            $process = $null
            $processArgs = @{
                Wait             = $true
                PassThru         = $true
                ErrorAction      = 'Stop'
                WorkingDirectory = $installerFiles[0].DirectoryName
            }
            $success = $false

            # Check if we're running as admin
            $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
            if (-not $isAdmin) {
                $processArgs.Verb = 'runas'
            }

            # Determine installer type based on filename and extension
            $installerType = 'exe'  # Default to exe
            
            # Special case for NSIS (Nullsoft) installers
            if ($installerName -match 'nullsoft') {
                $installerType = 'nullsoft'
            }
            # Special case for Inno Setup installers
            elseif ($installerName -match 'inno' -or $installerName -match '^setup_') {
                $installerType = 'inno'
            }
            # Special case for MSI installers
            elseif ($extension -eq 'msi') {
                $installerType = 'msi'
            }
            # Special case for MSIX/APPX packages
            elseif ($extension -in @('msix', 'appx', 'msixbundle', 'appxbundle')) {
                $installerType = 'msix'
            }
            # Special case for zip files
            elseif ($extension -eq 'zip') {
                $installerType = 'zip'
            }

            Write-Host "Detected installer type: $installerType" -ForegroundColor Cyan

            switch ($installerType) {
                'msi' {
                    $processArgs.ArgumentList = @("/i", "`"$installerPath`"", "/qn", "/norestart")
                    $processArgs.FilePath = 'msiexec.exe'
                    $process = Start-Process @processArgs
                    $success = ($process.ExitCode -eq 0) -or ($process.ExitCode -eq 3010)
                }
                'nullsoft' {
                    $processArgs.ArgumentList = @("/S")
                    $processArgs.FilePath = $installerPath
                    $process = Start-Process @processArgs
                    $success = $process.ExitCode -eq 0
                }
                'inno' {
                    $processArgs.ArgumentList = @("/VERYSILENT", "/NORESTART")
                    $processArgs.FilePath = $installerPath
                    $process = Start-Process @processArgs
                    $success = $process.ExitCode -eq 0
                }
                'msix' {
                    if (-not $isAdmin) {
                        Write-Host "Admin rights required for installing $extension packages." -ForegroundColor Yellow
                        $failedCount++
                        continue
                    }
                    try {
                        Add-AppxPackage -Path $installerPath -ForceApplicationShutdown -ErrorAction Stop
                        $success = $true
                    }
                    catch {
                        Write-Host "Error installing $installerName : $_" -ForegroundColor Red
                        $success = $false
                    }
                }
                'zip' {
                    try {
                        $extractPath = Join-Path -Path (Split-Path -Path $installerPath -Parent) -ChildPath ([System.IO.Path]::GetFileNameWithoutExtension($installerPath))
                        Expand-Archive -Path $installerPath -DestinationPath $extractPath -Force -ErrorAction Stop
                        Write-Host "Extracted to: $extractPath" -ForegroundColor Green
                        $success = $true
                    }
                    catch {
                        $success = $false
                    }
                }
                default {
                    Write-Host "Unsupported installer type: $extension" -ForegroundColor Yellow
                    $failedCount++
                    continue
                }
            }

            if ($success) {
                Write-Host "Successfully installed $pkgName" -ForegroundColor Green
                $successCount++
            }
            else {
                $exitCode = $process ? $process.ExitCode : "N/A"
                Write-Host "Failed to install $pkgName. Exit code: $exitCode" -ForegroundColor Red
                $failedCount++
            }
        }
        catch {
            Write-Host "Error installing $pkgName`: $_" -ForegroundColor Red
            $failedCount++
        }
    }

    # Display summary
    Write-Host "`n=== Installation Summary ===" -ForegroundColor Cyan
    Write-Host "Successfully installed: $successCount" -ForegroundColor Green
    if ($failedCount -gt 0) {
        Write-Host "Failed to install: $failedCount" -ForegroundColor Red
    }
    Write-Host "Total packages processed: $($packages.Count)" -ForegroundColor White
    
    return $failedCount -eq 0
}

#endregion

#region Main Menu

function Show-MainMenu {
    param (
        [string]$Title = 'Winget Upgrade Helper v0.2.0'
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
    Write-Host "7. Download and install from CSV"
    Write-Host "8. Install offline packages from CSV"
    
    # System section
    Write-Host "`n=== System ===" -ForegroundColor Green
    Write-Host "9. Check winget version"
    Write-Host "10. View logs"

    Write-Host "`n0. Exit"
}

#endregion

#region Menu Action Functions
{ { ... } }

function Invoke-DownloadPendingUpdates {
    Write-Host "`n=== Download Pending Updates ===" -ForegroundColor Yellow
    $updates = Get-AvailableUpdates
    
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to download." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nFound $($updates.Count) available updates:" -ForegroundColor Cyan
    foreach ($_ in $updates) {
        Write-Host "- $($_.Name) ($($_.Id)) - $($_.Version) -> $($_.Available)" -ForegroundColor White
    }
    
    $selectedUpdates = $updates | Out-GridView -Title "Select packages to download" -PassThru
    
    if ($selectedUpdates -and $selectedUpdates.Count -gt 0) {
        $downloadDir = Get-DownloadDirectory
        if ($downloadDir) {
            $upgradesList = $selectedUpdates | ForEach-Object {
                [PSCustomObject]@{
                    Id        = $_.Id.Trim()
                    Name      = $_.Name.Trim()
                    Version   = $_.Version.Trim()
                    Available = $_.Available.Trim()
                    Source    = $_.Source.Trim()
                    Selected  = $false
                }
            }
            
            if ($upgradesList.Count -gt 0) {
                Download-OfflineInstallers -Packages $upgradesList -BaseDownloadDirectory $downloadDir
            }
            else {
                Write-Host "No valid packages selected for download." -ForegroundColor Yellow
            }
        }
    }
    else {
        Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
    }
}

function Invoke-InstallOfflinePackagesFromCsv {
    Write-Host "`n=== Install Offline Packages from CSV ===" -ForegroundColor Yellow
    $csvPath = Read-Host "Enter path to CSV file with offline installers"
    if (-not [string]::IsNullOrWhiteSpace($csvPath)) {
        Install-OfflinePackages -CsvPath $csvPath
    }
    else {
        Write-Host "No CSV file path provided." -ForegroundColor Yellow
    }
}

function Invoke-CheckWingetVersion {
    try {
        $version = & $script:wingetPath --version 2>&1
        Write-Host "`nWinget version: $version" -ForegroundColor Green
    }
    catch {
        Write-Host "`nFailed to get winget version: $_" -ForegroundColor Red
    }
}

function Invoke-ImportUpdatesFromCsv {
    Write-Host "`n=== Import Updates from CSV ===" -ForegroundColor Yellow
    $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
    
    if ([string]::IsNullOrWhiteSpace($inputPath)) {
        Write-Host "No path provided. Operation cancelled." -ForegroundColor Yellow
        return
    }
    
    # Check if the path is a directory
    if (Test-Path -Path $inputPath -PathType Container) {
        # Get all CSV files in the directory
        $csvFiles = Get-ChildItem -Path $inputPath -Filter "*.csv" -File | Select-Object -ExpandProperty FullName
        
        if ($csvFiles.Count -eq 0) {
            Write-Host "No CSV files found in directory: $inputPath" -ForegroundColor Yellow
            return
        }
        
        if ($csvFiles.Count -eq 1) {
            $csvPath = $csvFiles[0]
            Write-Host "Using CSV file: $csvPath" -ForegroundColor Cyan
        }
        else {
            # Let user select a file if multiple CSVs found
            Write-Host "`nMultiple CSV files found. Please select one:" -ForegroundColor Yellow
            for ($i = 0; $i -lt $csvFiles.Count; $i++) {
                Write-Host "$($i + 1). $($csvFiles[$i])" -ForegroundColor Cyan
            }
            
            $selectedIndex = Read-Host "`nEnter the number of the file to use"
            if (-not [int]::TryParse($selectedIndex, [ref]$null) -or 
                [int]$selectedIndex -lt 1 -or 
                [int]$selectedIndex -gt $csvFiles.Count) {
                Write-Host "Invalid selection. Operation cancelled." -ForegroundColor Red
                return
            }
            
            $csvPath = $csvFiles[[int]$selectedIndex - 1]
        }
    }
    else {
        # Use the provided path directly
        $csvPath = $inputPath
    }
    
    # Final check if the file exists
    if (-not (Test-Path -Path $csvPath -PathType Leaf)) {
        Write-Host "CSV file not found: $csvPath" -ForegroundColor Red
        return
    }
    
    try {
        $packages = Import-Csv -Path $csvPath -ErrorAction Stop
        
        if ($packages.Count -eq 0) {
            Write-Host "No packages found in the CSV file." -ForegroundColor Yellow
            return
        }
        
        # Check for required columns
        $requiredColumns = @('Id', 'Name', 'Version', 'Available')
        $csvColumns = ($packages | Get-Member -MemberType NoteProperty).Name
        $missingColumns = $requiredColumns | Where-Object { $_ -notin $csvColumns }
        
        if ($missingColumns) {
            Write-Host "CSV file is missing required columns: $($missingColumns -join ', ')" -ForegroundColor Red
            return
        }
        
        Write-Host "`nFound $($packages.Count) packages in the CSV file:" -ForegroundColor Green
        $packages | Select-Object -First 5 | Format-Table -AutoSize
        if ($packages.Count -gt 5) {
            Write-Host "... and $($packages.Count - 5) more packages" -ForegroundColor Gray
        }
        
        $confirm = Read-Host "`nDo you want to install these packages? (Y/N)"
        if ($confirm -ne 'Y' -and $confirm -ne 'y') {
            Write-Host "Installation cancelled by user." -ForegroundColor Yellow
            return
        }
        
        $successCount = 0
        $failCount = 0
        
        foreach ($pkg in $packages) {
            try {
                Write-Host "`nInstalling $($pkg.Name) ($($pkg.Id))..." -ForegroundColor Cyan
                
                # Build the winget install command
                $installArgs = @(
                    "install",
                    "--id", $pkg.Id,
                    "--exact",
                    "--accept-package-agreements",
                    "--accept-source-agreements"
                )
                
                if (-not [string]::IsNullOrWhiteSpace($pkg.Available)) {
                    $installArgs += "--version"
                    $installArgs += $pkg.Available
                }
                
                $process = Start-Process -FilePath "winget" -ArgumentList $installArgs -NoNewWindow -Wait -PassThru
                
                if ($process.ExitCode -eq 0) {
                    Write-Host "Successfully installed $($pkg.Name)" -ForegroundColor Green
                    $successCount++
                }
                else {
                    Write-Host "Failed to install $($pkg.Name) (Exit code: $($process.ExitCode))" -ForegroundColor Red
                    $failCount++
                }
            }
            catch {
                Write-Host "Error installing $($pkg.Name): $_" -ForegroundColor Red
                $failCount++
            }
        }
        
        # Show summary
        Write-Host "`n=== Installation Summary ===" -ForegroundColor Cyan
        Write-Host "Successfully installed: $successCount" -ForegroundColor Green
        if ($failCount -gt 0) {
            Write-Host "Failed to install: $failCount" -ForegroundColor Red
        }
    }
    catch {
        Write-Host "Error processing CSV file: $_" -ForegroundColor Red
        if ($_.Exception -is [System.IO.IOException]) {
            Write-Host "The file might be in use by another process." -ForegroundColor Yellow
        }
    }
}

#endregion

function Invoke-ListAvailableUpdates {
    Write-Host "`n=== List Available Updates ===" -ForegroundColor Yellow
    $updates = Get-AvailableUpdates
    
    if ($updates) {
        $updates | Format-Table -AutoSize
        Write-Host "`nFound $($updates.Count) available updates." -ForegroundColor Green
    }
    else {
        Write-Host "No updates available." -ForegroundColor Yellow
    }
}

# Main script execution
try {
    :mainLoop while ($true) {
        Show-MainMenu
        $selection = Read-Host "`nPlease make a selection (0-10)"

        # Clear any existing errors
        $Error.Clear()

        switch ($selection) {
            '0' { 
                # Exit the application cleanly
                break mainLoop
            }
            '1' { Invoke-ListAvailableUpdates; Pause-ForUser }
            '2' { Invoke-InstallSpecificUpdates; Pause-ForUser }
            '3' { Invoke-InstallAllUpdates; Pause-ForUser }
            '4' { Invoke-DownloadPendingUpdates; Pause-ForUser }
            '5' { Invoke-SearchAndDownloadPackage; Pause-ForUser }
            '6' { Invoke-ExportUpdatesToCsv; Pause-ForUser }
            '7' { Invoke-DownloadUsingCsv; Pause-ForUser }
            '8' { Invoke-InstallOfflinePackagesFromCsv; Pause-ForUser }
            '9' { Invoke-CheckWingetVersion; Pause-ForUser }
            '10' { Invoke-ViewLogs; Pause-ForUser }
            default {
                Write-Host "Invalid selection. Please try again." -ForegroundColor Red
                Start-Sleep -Seconds 1
            }
        }
    }
    
    Write-Host "`nThank you for using Winget Upgrade Helper!" -ForegroundColor Green
}
catch {
    Write-Host "`nAn error occurred: $_" -ForegroundColor Red
    if ($_.Exception.InnerException) {
        Write-Host "Inner exception: $($_.Exception.InnerException.Message)" -ForegroundColor Red
    }
    Write-Host "`nStack trace:" -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor Red
    Pause-ForUser
}
