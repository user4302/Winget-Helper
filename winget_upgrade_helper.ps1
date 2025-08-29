# Function to log messages to a file
function Log-Message {
    param (
        [string]$Message,
        [string]$Tag
    )
    $timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $logMessage = "[$timestamp][$Tag] $Message"
    $logDirectory = Join-Path -Path (Get-Location) -ChildPath "logs"
    if (-Not (Test-Path -Path $logDirectory)) {
        New-Item -ItemType Directory -Path $logDirectory | Out-Null
    }
    $logFile = Join-Path -Path $logDirectory -ChildPath "$(Get-Date -Format 'yyyyMMdd').log"
    $logMessage | Out-File -FilePath $logFile -Append -Encoding UTF8
}

# Function to parse winget text output into structured objects
function ConvertFrom-WingetTextOutput {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true, ValueFromPipeline = $true)]
        [array]$Output,
        
        [switch]$AsObject
    )
    
    begin {
        $result = [PSCustomObject]@{
            Updates      = @()
            Warnings     = @()
            SpecialCases = @()
        }
        
        $inTable = $false
        $headerProcessed = $false
    }
    
    process {
        foreach ($line in $Output) {
            $line = $line.Trim()
            
            # Skip empty lines
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            
            # Check for table header
            if ($line -match '^Name\s+Id\s+Version\s+Available\s+Source') {
                $inTable = $true
                $headerProcessed = $true
                continue
            }
            
            # Process table rows
            if ($inTable -and $headerProcessed) {
                # Split on 2+ spaces to handle the columns
                $fields = $line -split '\s{2,}'
                
                if ($fields.Count -ge 5) {
                    $updateObj = [PSCustomObject]@{
                        Name      = $fields[0].Trim()
                        Id        = $fields[1].Trim()
                        Version   = $fields[2].Trim()
                        Available = $fields[3].Trim()
                        Source    = $fields[4].Trim()
                        IsSpecial = $false
                    }
                    $result.Updates += $updateObj
                }
            }
            
            # Handle special cases like version numbers that can't be determined
            if ($line -match '(\d+)\s+package\(s\)\s+have\s+version\s+numbers\s+that\s+cannot\s+be\s+determined') {
                $result.Warnings += $line
            }
        }
    }
    
    end {
        if ($AsObject) {
            return $result
        }
        else {
            # Format the output for display
            $output = @()
            
            if ($result.Updates.Count -gt 0) {
                $output += "`nThe following updates are available:"
                $output += ($result.Updates | Format-Table -AutoSize | Out-String).Trim()
            }
            
            if ($result.Warnings.Count -gt 0) {
                $output += "`nNote: " + ($result.Warnings -join "; ")
            }
            
            return $output -join "`n"
        }
    }
}

# Function to format winget updates
function Format-WingetUpdates {
    param (
        [array]$Updates
    )
    
    # If no updates, return empty string
    if ($null -eq $Updates -or $Updates.Count -eq 0) {
        return "No updates available."
    }
    
    # Calculate column widths based on content
    $nameMax = 20
    $idMax = 20
    $versionMax = 10
    $availableMax = 10
    
    # Find maximum lengths for each column
    foreach ($update in $Updates) {
        if ($update.Name -and $update.Name.Length -gt $nameMax) { 
            $nameMax = [Math]::Min(50, $update.Name.Length) 
        }
        if ($update.Id -and $update.Id.Length -gt $idMax) { 
            $idMax = [Math]::Min(40, $update.Id.Length) 
        }
        if ($update.Version -and $update.Version.Length -gt $versionMax) { 
            $versionMax = [Math]::Min(20, $update.Version.Length) 
        }
        if ($update.Available -and $update.Available.Length -gt $availableMax) { 
            $availableMax = [Math]::Min(20, $update.Available.Length) 
        }
    }
    
    # Ensure minimum widths
    $nameWidth = [Math]::Max(20, $nameMax + 2)
    $idWidth = [Math]::Max(20, $idMax + 2)
    $versionWidth = [Math]::Max(10, $versionMax + 2)
    $availableWidth = [Math]::Max(10, $availableMax + 2)
    
    # Create header
    $header = "{0,-$nameWidth}{1,-$idWidth}{2,-$versionWidth}{3,-$availableWidth}" -f 
        "Name", "ID", "Current", "Available"
    $divider = "-" * ($nameWidth + $idWidth + $versionWidth + $availableWidth)
    
    $formattedUpdates = @($header, $divider)
    
    foreach ($update in $Updates) {
        try {
            # Get the name, using the raw name if available
            $name = if ($update.Name) { 
                # If the name contains a version number at the end (like "App 1.2.3"), remove it
                $cleanName = $update.Name.Trim()
                if ($cleanName -match '^(.+?)\s+\d+(\.\d+)*$') {
                    $matches[1].Trim()
                } else {
                    $cleanName
                }
            } else { 
                # If no name, try to use the ID as a fallback
                if ($update.Id) {
                    # Remove common prefixes from ID (like "Publisher.")
                    $idParts = $update.Id.Split('.')
                    if ($idParts.Count -gt 1) {
                        $idParts[-1]  # Take the last part (usually the app name)
                    } else {
                        $update.Id
                    }
                } else {
                    "Unknown"
                }
            }
            
            # Get the ID, ensuring it's not the same as the version
            $id = if ($update.Id) { $update.Id.Trim() } else { "" }
            $version = if ($update.Version) { 
                ($update.Version -replace '^[^\d]*', '' -replace '[^\d\.]*$', '').Trim() 
            } else { "" }
            
            $available = if ($update.Available) { 
                ($update.Available -replace '^[^\d]*', '' -replace '[^\d\.]*$', '').Trim() 
            } else { "" }
            
            # Ensure we have valid values
            if ([string]::IsNullOrWhiteSpace($version)) { $version = "Unknown" }
            if ([string]::IsNullOrWhiteSpace($available)) { $available = "Unknown" }
            
            # Truncate values if needed
            $displayName = if ($name.Length -gt $nameWidth - 3) { 
                $name.Substring(0, $nameWidth - 3) + "..." 
            } else { $name }
            
            $displayId = if ($id.Length -gt $idWidth - 3) { 
                $id.Substring(0, $idWidth - 3) + "..." 
            } else { $id }
            
            # Format the line with proper alignment
            $formattedLine = "{0,-$nameWidth}{1,-$idWidth}{2,-$versionWidth}{3,-$availableWidth}" -f 
                $displayName,
                $displayId,
                $version,
                $available
                
            $formattedUpdates += $formattedLine
        }
        catch {
            Write-Host "Warning: Failed to format update: $_" -ForegroundColor Yellow
            Write-Host "Problematic update data: " -ForegroundColor Yellow -NoNewline
            Write-Host ($update | ConvertTo-Json -Compress) -ForegroundColor Yellow
            continue
        }
    }
    
    # Return the formatted output as a single string
    return $formattedUpdates -join "`n"
}

# Get winget path from environment
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

if (-not (Test-Path $wingetPath)) {
    Write-Host "Error: winget not found at $wingetPath" -ForegroundColor Red
    exit 1
}

function List-WingetUpdates {
    [CmdletBinding()]
    param (
        [switch]$AsObject
    )
    
    Write-Host "Checking for available updates..." -ForegroundColor Cyan
    Log-Message "Checking for available updates..." "output"
    Write-Host "Running winget command from: $wingetPath" -ForegroundColor Cyan
    
    # Initialize result array
    $result = @()
    
    # Path to winget
    $wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
    
    # Check if winget is installed
    if (-not (Test-Path $wingetPath)) {
        Write-Error "Winget not found at $wingetPath. Please install the App Installer from the Microsoft Store."
        return $result
    }
    
    # Get the updates without showing progress
    $ProgressPreference = 'SilentlyContinue'
    
    try {
        # Create a temporary file for the output
        $outputFile = [System.IO.Path]::GetTempFileName()
        
        # Run winget with --disable-interactivity to suppress progress bars
        $process = Start-Process -FilePath $wingetPath -ArgumentList @("upgrade", "--disable-interactivity", "--accept-source-agreements", "--include-unknown") `
            -NoNewWindow -PassThru -RedirectStandardOutput $outputFile -Wait -ErrorAction Stop
        
        # Read the output from the file
        if (Test-Path $outputFile) {
            $output = Get-Content -Path $outputFile -ErrorAction SilentlyContinue
            
            # Filter out progress indicators and empty lines
            $output = $output | Where-Object { 
                $line = $_.Trim()
                $line -and 
                -not ($line -match '^[\-\\/|\s]+$') -and 
                -not ($line -match '^\d+%$') -and 
                -not ($line -match '^[█░▒▓\s]+\d+%$') -and
                -not ($line -match '^\d+ upgrades? available') -and
                $line -notmatch '^[\s\-]+$'
            }
        } else {
            Log-Message "Failed to read output file: $outputFile" "error"
            return @()
        }
        
        # Process the output line by line
        $inTable = $false
        $headerSkipped = $false
        $result = @()
        
        # Find the header line
        $headerLine = $output | Where-Object { $_ -match '^Name\s+Id\s+Version\s+Available\s+Source$' } | Select-Object -First 1
        
        if (-not $headerLine) {
            Log-Message "Could not find table header in winget output" "error"
            return $result
        }
        
        $inTable = $true
        $headerSkipped = $true  # Skip the header line itself
        
        # Process each line after the header
        foreach ($line in $output) {
            $line = $line.Trim()
            if (-not $line) { continue }
            
            # Skip the header line and divider
            if ($line -match '^Name\s+Id\s+Version\s+Available\s+Source$' -or $line -match '^[-]+$') {
                continue
            }
            
            # Process table rows
            # Skip if line is too short to contain package info
            if ($line.Length -lt 50) { 
                Log-Message "Skipping short line: $line" "debug"
                continue 
            }
            
            try {
                # Extract fields using fixed-width parsing based on the header positions
                $name = $line.Substring(0, 40).Trim()
                $id = ''
                $version = ''
                $available = ''
                $source = 'winget'
                
                # Extract ID (starts at position 40, up to 30 chars)
                if ($line.Length -gt 40) {
                    $endIdx = [Math]::Min(70, $line.Length)
                    $id = $line.Substring(40, $endIdx - 40).Trim()
                }
                
                # Extract Version (starts at position 70, up to 15 chars)
                if ($line.Length -gt 70) {
                    $endIdx = [Math]::Min(85, $line.Length)
                    $version = $line.Substring(70, $endIdx - 70).Trim()
                }
                
                # Extract Available (starts at position 85, up to 15 chars)
                if ($line.Length -gt 85) {
                    $endIdx = [Math]::Min(100, $line.Length)
                    $available = $line.Substring(85, $endIdx - 85).Trim()
                }
                
                # Extract Source (starts at position 100)
                if ($line.Length -gt 100) {
                    $source = $line.Substring(100).Trim()
                }
                
                # Clean up the name (remove version numbers in parentheses or brackets)
                $cleanName = $name -replace '\s*\d+(\.\d+)*$', '' -replace '\s*\([^)]+\)$', '' -replace '\s*\[[^]]+\]$', ''
                
                # If name is empty, use part of the ID
                if ([string]::IsNullOrWhiteSpace($cleanName)) {
                    $idParts = $id.Split('.')
                    $cleanName = $idParts[-1] -replace '([a-z])([A-Z])', '$1 $2'
                }
                
                # Clean up version numbers (remove non-numeric/period characters)
                $version = $version -replace '[^\d\.]', ''
                $available = $available -replace '[^\d\.]', ''
                
                # Create update object
                $updateObj = [PSCustomObject]@{
                    Name = $cleanName
                    Id = $id
                    Version = $version
                    Available = $available
                    Source = $source
                }
                
                # Add to results
                $result += $updateObj
                
                # Log the parsed package
                Log-Message "Found update: $($updateObj.Name) ($($updateObj.Id)) $($updateObj.Version) -> $($updateObj.Available)" "debug"
                
            } catch {
                Log-Message "Error parsing line: $line. Error: $_" "error"
            }
                    
                    # If name is empty after cleaning, use the ID (without the publisher part)
                    if ([string]::IsNullOrWhiteSpace($cleanName)) {
                        $idParts = $id.Split('.')
                        $cleanName = $idParts[-1] -replace '([a-z])([A-Z])', '$1 $2'  # Convert camelCase to spaces
                    }
                    
                    # Create the update object
                    $updateObj = [PSCustomObject]@{
                        Name      = $cleanName
                        Id        = $id
                        Version   = $version
                        Available = $available
                        Source    = $source
                    }
                    
                    # Add to results
                    $result += $updateObj
                    
                    # Log the parsed package
                    Log-Message "Found update: $($updateObj.Name) ($($updateObj.Id)) $($updateObj.Version) -> $($updateObj.Available)" "debug"
                    
                } catch {
                    Log-Message "Error parsing line: $line. Error: $_" "error"
                }
            }
        }
        
        return $result
    }
    catch {
        $errorMsg = "Error processing winget output: $_"
        Write-Host $errorMsg -ForegroundColor Red
        Log-Message $errorMsg "error"
        return $result
    }
}


function Get-DownloadsFolderPath {
    $shell = New-Object -ComObject Shell.Application
    $downloadsFolder = $shell.Namespace('shell:Downloads').Self.Path
    Log-Message "Downloads folder path: $downloadsFolder" "system"
    return $downloadsFolder
}

# Function to save updates offline (Note: winget does not support this directly)
function Save-OfflineInstallers {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [string]$BaseDownloadDirectory,
        [Parameter(Mandatory = $true)]
        [hashtable]$UpgradesList
    )
    
    # Combine regular and special case updates for downloading
    $allUpdates = $UpgradesList.Updates + $UpgradesList.SpecialCases
    
    if ($allUpdates.Count -eq 0) {
        Write-Host "No updates available to download." -ForegroundColor Yellow
        Log-Message "No updates available to download." "output"
        return
    }
    
    # Create the base download directory if it doesn't exist
    if (-Not (Test-Path -Path $BaseDownloadDirectory)) {
        try {
            New-Item -ItemType Directory -Path $BaseDownloadDirectory -ErrorAction Stop | Out-Null
            Log-Message "Created base download directory: $BaseDownloadDirectory" "system"
        }
        catch {
            $errorMsg = "Failed to create base download directory $BaseDownloadDirectory. Error: $_"
            Write-Host $errorMsg -ForegroundColor Red
            Log-Message $errorMsg "error"
            return
        }
    }
    
    $successCount = 0
    $failureCount = 0
    
    foreach ($update in $allUpdates) {
        $packageName = $update.Name
        $packageId = $update.Id
        $packageVersion = $update.Available
        $isSpecial = $update.IsSpecial
        
        # Create a directory for this package
        $updateDir = Join-Path -Path $BaseDownloadDirectory -ChildPath $packageId
        
        if (-Not (Test-Path -Path $updateDir)) {
            try {
                New-Item -ItemType Directory -Path $updateDir -ErrorAction Stop | Out-Null
                Log-Message "Created package directory: $updateDir" "system"
            }
            catch {
                $errorMsg = "Failed to create directory $updateDir. Error: $_"
                Write-Host $errorMsg -ForegroundColor Red
                Log-Message $errorMsg "error"
                $failureCount++
                continue
            }
        }
        
        # Check if the main installer file already exists
        $existingFiles = Get-ChildItem -Path $updateDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
        if ($existingFiles.Count -gt 0) {
            Write-Host "`nFiles already exist for $packageName in $updateDir. Skipping download." -ForegroundColor Yellow
            Log-Message "Files already exist for $packageName in $updateDir. Skipping download." "output"
            $successCount++
            continue
        }

        Write-Host "`nDownloading $packageName version $packageVersion to $updateDir..."
        Log-Message "Downloading $packageName version $packageVersion to $updateDir..." "output"
        
        # Build the winget command
        $wingetCommand = "winget download --id `"$packageId`" --version `"$packageVersion`" --download-directory `"$updateDir`" --accept-package-agreements --accept-source-agreements --disable-interactivity"
        
        # For special cases, we might need to add --verbose for more detailed output
        if ($isSpecial) {
            $wingetCommand += " --verbose"
            Write-Host "Note: This package requires explicit version targeting" -ForegroundColor Yellow
        }
        
        Log-Message "Executing: $wingetCommand" "winget input"
        
        try {
            $output = Invoke-Expression $wingetCommand 2>&1
            
            if ($LASTEXITCODE -eq 0) {
                Write-Host "Successfully downloaded $packageName version $packageVersion." -ForegroundColor Green
                Log-Message "Successfully downloaded $packageName version $packageVersion." "success"
                $successCount++
                
                # Check for dependencies directory and log its contents
                $dependenciesDir = Join-Path -Path $updateDir -ChildPath "Dependencies"
                if (Test-Path -Path $dependenciesDir) {
                    $dependencies = Get-ChildItem -Path $dependenciesDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
                    if ($dependencies.Count -gt 0) {
                        Write-Host "  - Downloaded $($dependencies.Count) dependencies" -ForegroundColor DarkGray
                        Log-Message "Downloaded $($dependencies.Count) dependencies for $packageName" "system"
                    }
                }
            }
            else {
                $errorMsg = "Failed to download {0} version {1}. Exit code: {2}" -f $packageName, $packageVersion, $LASTEXITCODE
                Write-Host $errorMsg -ForegroundColor Red
                $outputText = $output -join "`n"
                Write-Host "Command output: $outputText" -ForegroundColor DarkGray
                Log-Message ("{0}`nOutput: {1}" -f $errorMsg, $outputText) "error"
                $failureCount++
            }
        }
        catch {
            $errorMsg = "Error downloading {0}: {1}" -f $packageName, $_.Exception.Message
            Write-Host $errorMsg -ForegroundColor Red
            Log-Message $errorMsg "error"
            $failureCount++
        }
    }
}

# Function to update and install all updates
function Install-AllUpdates {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [hashtable]$UpgradesList
    )
    
    Log-Message "Starting installation of all available updates..." "output"
    
    $successCount = 0
    $failureCount = 0
    
    # Combine regular and special case updates for installation
    $allUpdates = $UpgradesList.Updates + $UpgradesList.SpecialCases
    
    if ($allUpdates.Count -eq 0) {
        Write-Host "No updates available to install." -ForegroundColor Yellow
        return
    }
    
    foreach ($update in $allUpdates) {
        $packageId = $update.Id
        $packageName = $update.Name
        $currentVersion = $update.Version
        $availableVersion = $update.Available
        $isSpecial = $update.IsSpecial
        
        Write-Host "`nInstalling update for $packageName ($currentVersion -> $availableVersion)..."
        
        try {
            $installCmd = "winget upgrade --id $packageId --silent --accept-package-agreements --accept-source-agreements --disable-interactivity"
            
            # For special cases, we need to explicitly specify the version
            if ($isSpecial) {
                $installCmd += " --version $availableVersion"
                Write-Host "Note: This package requires explicit version targeting" -ForegroundColor Yellow
            }
            
            $installOutput = Invoke-Expression $installCmd 2>&1
            
            if ($LASTEXITCODE -eq 0) {
                $successMsg = "Successfully installed {0} {1}" -f $packageName, $availableVersion
                Write-Host $successMsg -ForegroundColor Green
                Log-Message $successMsg "success"
                $successCount++
            }
            else {
                $errorMsg = $installOutput -join "`n"
                $errorText = "Failed to install {0}: {1}" -f $packageName, $errorMsg
                Write-Host $errorText -ForegroundColor Red
                Log-Message $errorText "error"
                $failureCount++
            }
        }
        catch {
            $errorText = "Error installing {0}: {1}" -f $packageName, $_.Exception.Message
            Write-Host $errorText -ForegroundColor Red
            Log-Message $errorText "error"
            $failureCount++
        }
    }
    
    # Display any warnings that were captured
    if ($UpgradesList.Warnings) {
        Write-Host "`nNote: " -ForegroundColor Yellow -NoNewline
        Write-Host ($UpgradesList.Warnings -join "`n")
    }
    
    Write-Host "`nUpdate summary: $successCount updates installed successfully, $failureCount updates failed."
    Log-Message "Update installation completed. Success: $successCount, Failed: $failureCount" "output"
}

# Function to export updates to a text file
function Export-UpdateList {
    [CmdletBinding()]
    param (
        [string]$DirectoryPath,
        [Parameter(Mandatory = $true)]
        [hashtable]$AvailableUpgrades
    )
    
    # Combine regular and special case updates
    $allUpdates = $AvailableUpgrades.Updates + $AvailableUpgrades.SpecialCases
    
    if ($allUpdates.Count -eq 0) {
        Write-Host "No updates available to export." -ForegroundColor Yellow
        Log-Message "No updates available to export." "output"
        return
    }

    # Ensure the directory exists
    if (-Not (Test-Path -Path $DirectoryPath)) {
        try {
            New-Item -ItemType Directory -Path $DirectoryPath -ErrorAction Stop | Out-Null
            Write-Host "Created directory: $DirectoryPath" -ForegroundColor Green
            Log-Message "Created directory: $DirectoryPath" "system"
        }
        catch {
            $errorMsg = "Failed to create directory $DirectoryPath. Error: $_"
            Write-Host $errorMsg -ForegroundColor Red
            Log-Message $errorMsg "error"
            return
        }
    }

    # Generate a file name with the current date and time
    $timestamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
    $fileName = "upgradeList_$timestamp.wuh"
    $filePath = Join-Path -Path $DirectoryPath -ChildPath $fileName

    try {
        # Convert the updates to CSV format
        $csvContent = $allUpdates | Select-Object Name, Id, Version, Available, Source, @{
            Name = 'IsSpecial'; Expression = { [int]$_.IsSpecial }
        } | ConvertTo-Csv -NoTypeInformation
        
        # Add a header comment with any warnings
        $header = @()
        if ($AvailableUpgrades.Warnings) {
            $header += "# " + ($AvailableUpgrades.Warnings -join "`n# ")
        }
        $header += $csvContent -join "`n"
        
        # Write the content to the file
        $header | Out-File -FilePath $filePath -Encoding UTF8
        
        Write-Host "Updates exported to $filePath" -ForegroundColor Green
        Log-Message "Exported $($allUpdates.Count) updates to $filePath" "success"
        
        # Return the file path for potential further processing
        return $filePath
    }
    catch {
        $errorMsg = "Failed to export updates. Error: $_"
        Write-Host $errorMsg -ForegroundColor Red
        Log-Message $errorMsg "error"
        throw
    }
}

# Function to download or install packages from a file
function Import-UpdateList {
    [CmdletBinding()]
    param (
        [string]$DirectoryPath
    )
    
    if (-Not (Test-Path -Path $DirectoryPath)) {
        Write-Host "Directory not found: $DirectoryPath" -ForegroundColor Red
        Log-Message "Directory not found: $DirectoryPath" "error"
        return
    }

    # Get all .wuh files in the directory
    $wuhFiles = Get-ChildItem -Path $DirectoryPath -Filter "*.wuh" | Sort-Object LastWriteTime -Descending
    
    if ($wuhFiles.Count -eq 0) {
        Write-Host "No .wuh files found in the directory." -ForegroundColor Yellow
        Log-Message "No .wuh files found in the directory." "output"
        return
    }

    # If multiple files exist, prompt the user to select one
    if ($wuhFiles.Count -gt 1) {
        Write-Host "`nMultiple .wuh files found. Please select one:" -ForegroundColor Cyan
        Log-Message "Multiple .wuh files found. Prompting user to select one" "output"
        
        # Display the 5 most recent files with numbers
        $maxFilesToShow = [Math]::Min(5, $wuhFiles.Count)
        for ($i = 0; $i -lt $maxFilesToShow; $i++) {
            Write-Host "$($i + 1). $($wuhFiles[$i].Name) (Updated: $($wuhFiles[$i].LastWriteTime))"
        }
        
        if ($wuhFiles.Count -gt $maxFilesToShow) {
            Write-Host "... and $($wuhFiles.Count - $maxFilesToShow) more files"
        }
        
        $fileChoice = Read-Host "`nEnter the number of the file you want to use (1-$($wuhFiles.Count)) or 'q' to quit"
        
        if ($fileChoice -eq 'q') {
            Write-Host "Operation cancelled." -ForegroundColor Yellow
            return
        }
        
        Log-Message "User selected file number: $fileChoice" "input"
        
        if (-not [int]::TryParse($fileChoice, [ref]$null) -or $fileChoice -lt 1 -or $fileChoice -gt $wuhFiles.Count) {
            Write-Host "Invalid selection. Returning to main menu." -ForegroundColor Red
            Log-Message "Invalid selection. Returning to main menu." "error"
            return
        }
        
        $selectedFile = $wuhFiles[$fileChoice - 1].FullName
    }
    else {
        $selectedFile = $wuhFiles[0].FullName
    }

    try {
        # Read the file content
        $fileContent = Get-Content -Path $selectedFile -Raw
        
        # Extract any header comments (lines starting with #)
        $headerComments = @()
        $csvContent = @()
        
        foreach ($line in ($fileContent -split "`r?`n")) {
            if ($line.StartsWith('#')) {
                $headerComments += $line.TrimStart('#')
            }
            elseif ($line.Trim() -ne '') {
                $csvContent += $line
            }
        }
        
        # Convert the CSV content to objects
        $packages = $csvContent | ConvertFrom-Csv
        
        if (-not $packages) {
            throw "No valid package data found in the file."
        }
        
        Log-Message "Successfully imported $($packages.Count) packages from file: $selectedFile" "system"
        
        # Display any header comments (warnings)
        if ($headerComments) {
            Write-Host "`nNotes:" -ForegroundColor Yellow
            $headerComments | ForEach-Object { Write-Host "- $_" -ForegroundColor Yellow }
            Write-Host ""
        }
        
        # Display the packages in a formatted table
        Write-Host "`nPackages available in the file '$([System.IO.Path]::GetFileName($selectedFile))':" -ForegroundColor Cyan
        
        # Group packages by special status
        $regularUpdates = $packages | Where-Object { [int]($_.IsSpecial) -eq 0 }
        $specialUpdates = $packages | Where-Object { [int]($_.IsSpecial) -eq 1 }
        
        if ($regularUpdates) {
            Write-Host "`nRegular Updates:" -ForegroundColor Green
            $regularUpdates | Format-Table -Property @(
                @{Name = "Name"; Expression = { $_.Name }; Width = 30 },
                @{Name = "Id"; Expression = { $_.Id }; Width = 40 },
                @{Name = "Current"; Expression = { $_.Version }; Width = 15 },
                @{Name = "Available"; Expression = { $_.Available }; Width = 15 },
                @{Name = "Source"; Expression = { $_.Source } }
            ) -AutoSize | Out-String
        }
        
        if ($specialUpdates) {
            Write-Host "`nSpecial Updates (require explicit version targeting):" -ForegroundColor Yellow
            $specialUpdates | Format-Table -Property @(
                @{Name = "Name"; Expression = { $_.Name }; Width = 30 },
                @{Name = "Id"; Expression = { $_.Id }; Width = 40 },
                @{Name = "Current"; Expression = { $_.Version }; Width = 15 },
                @{Name = "Available"; Expression = { $_.Available }; Width = 15 },
                @{Name = "Source"; Expression = { $_.Source } }
            ) -AutoSize | Out-String
        }
        
        # Create a hashtable in the format expected by other functions
        $updatesObject = @{
            Updates      = $regularUpdates
            SpecialCases = $specialUpdates
            Warnings     = $headerComments
        }
        
        # Prompt the user to choose an action
        Write-Host "`n" + ("=" * 50)
        Write-Host " Package Options" -ForegroundColor Cyan
        Write-Host ("=" * 50)
        Write-Host "d. Download packages"
        Write-Host "i. Install packages"
        Write-Host "m. Return to main menu"
        Write-Host ("=" * 50)

        do {
            $choice = Read-Host "`nPlease enter your choice (d, i, or m)"
            $choice = $choice.Trim().ToLower()
            
            switch ($choice) {
                'd' {
                    $defaultDownloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
                    $downloadDir = Read-Host "Enter base download directory (default: $defaultDownloadDir)"
                    
                    if ([string]::IsNullOrWhiteSpace($downloadDir)) {
                        $downloadDir = $defaultDownloadDir
                    }
                    
                    Log-Message "User chose to download packages to: $downloadDir" "input"
                    Download-OfflineInstallers -BaseDownloadDirectory $downloadDir -UpgradesList $updatesObject
                    break
                }
                'i' {
                    Log-Message "User chose to install packages" "input"
                    Install-AllUpdates -UpgradesList $updatesObject
                    break
                }
                'm' {
                    Write-Host "Returning to main menu." -ForegroundColor Yellow
                    return
                }
                default {
                    Write-Host "Invalid choice. Please enter 'd', 'i', or 'm'." -ForegroundColor Red
                }
            }
        } while ($true)
    }
    catch {
        $errorMsg = "Error processing file '$selectedFile': $_"
        Write-Host $errorMsg -ForegroundColor Red
        Log-Message $errorMsg "error"
        return
    }
}

# Main script execution loop
function Show-MainMenu {
    Clear-Host
    Write-Host @"
╔══════════════════════════════╗
║   WINGET UPDATE HELPER v1.0  ║
╚══════════════════════════════╝
"@ -ForegroundColor Cyan
    
    Write-Host "1. Check for updates" -ForegroundColor Green
    Write-Host "2. Import updates from file" -ForegroundColor Yellow
    Write-Host "0. Exit" -ForegroundColor Red
    
    $choice = Read-Host "`nPlease enter your choice (0-2)"
    return $choice.Trim()
}

function Show-UpdateOptions {
    param (
        [Parameter(Mandatory = $true)]
        [PSCustomObject]$Updates
    )
    
    Clear-Host
    
    # Display the updates
    $output = @()
    
    # Display regular updates
    if ($Updates.Updates -and $Updates.Updates.Count -gt 0) {
        $output += "`nThe following updates are available:"
        $output += Format-WingetUpdates -Updates $Updates.Updates
    }
    
    # Display special cases
    if ($Updates.SpecialCases -and $Updates.SpecialCases.Count -gt 0) {
        $output += "`n`nThe following packages have an upgrade available, but require explicit targeting for upgrade:"
        $output += Format-WingetUpdates -Updates $Updates.SpecialCases
    }
    
    # Display any warnings
    if ($Updates.Warnings -and $Updates.Warnings.Count -gt 0) {
        $output += "`n`nNote: " + ($Updates.Warnings -join "; ")
    }
    
    Write-Host ($output -join "`n") -ForegroundColor Cyan
    
    Write-Host @"
╔══════════════════════════════╗
║      UPDATE OPTIONS          ║
╚══════════════════════════════╝
"@ -ForegroundColor Cyan
    
    Write-Host "d. Download offline installers" -ForegroundColor Green
    Write-Host "i. Install updates" -ForegroundColor Yellow
    Write-Host "e. Export updates to file" -ForegroundColor Magenta
    Write-Host "m. Return to main menu" -ForegroundColor Gray
    
    $choice = Read-Host "`nPlease enter your choice (d, i, e, or m)"
    return $choice.Trim().ToLower()
}

# Main script execution
Clear-Host
Write-Host "Initializing Winget Update Helper..." -ForegroundColor Cyan

# Check if winget is available
try {
    $wingetVersion = winget --version
    Write-Host "Winget version: $wingetVersion" -ForegroundColor Green
}
catch {
    Write-Host "Error: Winget is not installed or not in the system PATH." -ForegroundColor Red
    Write-Host "Please install Windows Package Manager (winget) and try again." -ForegroundColor Yellow
    exit 1
}

# Create necessary directories
$downloadsDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
$exportDir = Join-Path -Path $downloadsDir -ChildPath "Export"

foreach ($dir in @($downloadsDir, $exportDir)) {
    if (-not (Test-Path -Path $dir)) {
        try {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
            Write-Host "Created directory: $dir" -ForegroundColor DarkGray
        }
        catch {
            Write-Host "Warning: Could not create directory $dir. Some features may not work properly." -ForegroundColor Yellow
        }
    }
}

# Main loop
while ($true) {
    $choice = Show-MainMenu
    
    switch ($choice) {
        '1' {
            # Check for updates
            $updates = List-WingetUpdates -AsObject
            
            # If we got an error message, display it and continue
            if ($updates -is [string]) {
                Write-Host $updates -ForegroundColor Red
                Write-Host "`nPress any key to continue..." -ForegroundColor Gray
                $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
                continue
            }
            
            if (($updates.Updates -and $updates.Updates.Count -gt 0) -or 
                ($updates.SpecialCases -and $updates.SpecialCases.Count -gt 0)) {
                do {
                    $updateChoice = Show-UpdateOptions -Updates $updates
                    
                    switch ($updateChoice) {
                        'd' {
                            $downloadDir = $downloadsDir
                            Write-Host "`nDownload directory: $downloadDir" -ForegroundColor Cyan
                            $customDir = Read-Host "Press Enter to use the default directory or specify a different path"
                            
                            if (-not [string]::IsNullOrWhiteSpace($customDir)) {
                                $downloadDir = $customDir
                            }
                            
                            Write-Host "`nDownloading installers to: $downloadDir" -ForegroundColor Cyan
                            
                            try {
                                Download-OfflineInstallers -BaseDownloadDirectory $downloadDir -UpgradesList $updates
                                Write-Host "`nPress any key to continue..." -ForegroundColor Gray
                                $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
                            }
                            catch {
                                Write-Host "Error during download: $_" -ForegroundColor Red
                                Write-Host "Press any key to continue..." -ForegroundColor Gray
                                $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
                            }
                        }
                        'i' {
                            $confirm = Read-Host "`nAre you sure you want to install all updates? (y/n)"
                            if ($confirm -eq 'y') {
                                try {
                                    Install-AllUpdates -UpgradesList $updates
                                }
                                catch {
                                    Write-Host "Error during installation: $_" -ForegroundColor Red
                                    Write-Host "Press any key to continue..." -ForegroundColor Gray
                                    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
                                }
                            }
                        }
                        'e' {
                            try {
                                $exportPath = Export-UpdateList -DirectoryPath $exportDir -AvailableUpgrades $updates
                                if ($exportPath) {
                                    Write-Host "Updates exported to: $exportPath" -ForegroundColor Green
                                    Write-Host "`nPress any key to continue..." -ForegroundColor Gray
                                    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
                                }
                            }
                            catch {
                                Write-Host "Error exporting updates: $_" -ForegroundColor Red
                                Write-Host "Press any key to continue..." -ForegroundColor Gray
                                $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
                            }
                        }
                        'm' { break } # Return to main menu
                        default {
                            Write-Host "`nInvalid choice. Please try again." -ForegroundColor Red
                            Start-Sleep -Seconds 1
                        }
                    }
                } while ($updateChoice -ne 'm')
            } 
            else {
                Write-Host "`nNo updates available." -ForegroundColor Yellow
                Write-Host "Press any key to continue..." -ForegroundColor Gray
                $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
            }
        }
        '2' {
            try {
                Import-UpdateList -DirectoryPath $exportDir
            }
            catch {
                Write-Host "Error importing updates: $_" -ForegroundColor Red
                Write-Host "Press any key to continue..." -ForegroundColor Gray
                $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
            }
        }
        '0' {
            Write-Host "`nThank you for using Winget Update Helper. Goodbye!" -ForegroundColor Cyan
            exit 0
        }
        default {
            Write-Host "`nInvalid choice. Please try again." -ForegroundColor Red
            Start-Sleep -Seconds 1
            Log-Message "Invalid choice: $choice" "error"
        }
    }
}