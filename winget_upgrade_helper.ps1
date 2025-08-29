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

# Function to list available updates
function List-WingetUpdates {
    [CmdletBinding()]
    param (
        [switch]$AsObject
    )
    if (-not $AsObject){
        Write-Host "Checking for available updates..."
        Log-Message "Checking for available updates..." "output"
    }
    
    # Get the updates without showing progress
    $wingetOutput = & {
        $originalProgressPreference = $ProgressPreference
        $ProgressPreference = 'SilentlyContinue'
        try {
            # Use --accept-source-agreements to prevent prompts and --disable-interactivity
            $output = & winget upgrade --accept-source-agreements --disable-interactivity 2>&1
            
            # If we got an error, return it
            if ($LASTEXITCODE -ne 0) {
                return $output -join "`n"
            }
            
            # Filter out progress indicators and other artifacts
            $cleanOutput = @()
            $inTable = $false
            
            foreach ($line in $output) {
                # Replace special ellipsis characters with regular dots
                $line = $line -replace [char]0x2026, '...'  # Replace horizontal ellipsis with three dots
                $trimmed = $line.Trim()
                
                # Skip empty lines and progress indicators
                if (-not $trimmed -or $trimmed -match '^[\-\\/|\s]+$' -or $trimmed -match '^\d+%$') {
                    continue
                }
                
                # Look for the start of the table
                if (-not $inTable -and $trimmed -match '^Name\s+Id\s+Version\s+Available\s+Source$') {
                    $inTable = $true
                    $cleanOutput += $trimmed
                    $cleanOutput += '-' * $trimmed.Length
                }
                # Add lines when we're in the table section
                elseif ($inTable) {
                    $cleanOutput += $trimmed
                }
            }
            
            # If we didn't find a table but have output, return it all
            if ($cleanOutput.Count -eq 0) {
                $output | Where-Object { $_.Trim().Length -gt 0 } | Out-String
            } else {
                $cleanOutput -join "`n"
            }
        }
        finally {
            $ProgressPreference = $originalProgressPreference
        }
    }
    
    if ($AsObject) {
        # Process output for object return (used internally by other functions)
        $wingetOutput -replace [char]0x2026, '...' -split "`r?`n" | Where-Object { 
            $_ -notmatch "[\u00C3\u00AE\u00C2\u00AA]" -and  # Match common encoding artifacts
            $_ -notmatch "Failed in attempting to" -and 
            $_ -notmatch "^Name\s+Id\s+Version\s+Available\s+Source$" -and
            $_ -notmatch "The following packages have an upgrade available" -and 
            $_ -notmatch "^\d+\s+package\(s\)\s+have\s+version\s+numbers\s+that\s+cannot\s+be\s+determined.\s+Use\s+--include-unknown\s+to\s+see\s+all\s+results\.$" -and
            $_ -match "\S"
        } | ForEach-Object {
            if ($_ -match "^\s*(.+?)\s{2,}(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s*$") {
                [PSCustomObject]@{
                    Name      = $matches[1].Trim()
                    Id        = $matches[2].Trim()
                    Version   = $matches[3].Trim()
                    Available = $matches[4].Trim()
                    Source    = $matches[5].Trim()
                }
            }
        }
    }
    else {
        # Return raw output for display
        $wingetOutput = $wingetOutput.Trim()
        Write-Host $wingetOutput
        return $wingetOutput
    }
}

# Function to get the actual Downloads folder path
function Get-DownloadsFolderPath {
    $shell = New-Object -ComObject Shell.Application
    $downloadsFolder = $shell.Namespace('shell:Downloads').Self.Path
    Log-Message "Downloads folder path: $downloadsFolder" "system"
    return $downloadsFolder
}

# Function to download updates offline (Note: winget does not support this directly)
function Download-OfflineInstallers {
    param (
        [string]$BaseDownloadDirectory,
        [array]$UpgradesList
    )
    foreach ($update in $UpgradesList) {
        $updateDir = Join-Path -Path $BaseDownloadDirectory -ChildPath $update.Id
        if (-Not (Test-Path -Path $updateDir)) {
            try {
                New-Item -ItemType Directory -Path $updateDir -ErrorAction Stop | Out-Null
                Log-Message "Created directory $updateDir" "system"
            }
            catch {
                Write-Host "Failed to create directory $updateDir. Error: $_" -ForegroundColor Red
                Log-Message "Failed to create directory $updateDir. Error: $_" "error"
                continue
            }
        }
        
        # Check if the main installer file already exists
        $existingFiles = Get-ChildItem -Path $updateDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
        if ($existingFiles.Count -gt 0) {
            Write-Host "`nFiles already exist for $($update.Name) in $updateDir. Skipping download." -ForegroundColor Yellow
            Log-Message "Files already exist for $($update.Name) in $updateDir. Skipping download." "output"
            continue
        }

        Write-Host "`nDownloading $($update.Name) version $($update.Available) to $updateDir..."
        Log-Message "Downloading $($update.Name) version $($update.Available) to $updateDir..." "output"
        $wingetCommand = "winget download --id `"$($update.Id)`" --version `"$($update.Available)`" --download-directory `"$updateDir`""
        Log-Message $wingetCommand "winget input"
        Invoke-Expression $wingetCommand
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Successfully downloaded $($update.Name) version $($update.Available)." -ForegroundColor Green
            Log-Message "Successfully downloaded $($update.Name) version $($update.Available)." "success"
        }
        else {
            Write-Host "Failed to download $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" -ForegroundColor Red
            Log-Message "Failed to download $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" "error"
        }

        # Check for dependencies and skip if they already exist
        $dependenciesDir = Join-Path -Path $updateDir -ChildPath "Dependencies"
        if (Test-Path -Path $dependenciesDir) {
            $existingDependencies = Get-ChildItem -Path $dependenciesDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
            if ($existingDependencies.Count -gt 0) {
                Write-Host "Dependencies already exist for $($update.Name) in $dependenciesDir. Skipping dependency download." -ForegroundColor Yellow
                Log-Message "Dependencies already exist for $($update.Name) in $dependenciesDir. Skipping dependency download." "output"
                continue
            }
        }
    }
}

# Function to update and install all updates
function Install-AllUpdates {
    param (
        [array]$UpgradesList
    )
    Write-Host "Upgrading all packages from the provided list..."
    Log-Message "Upgrading all packages from the provided list..." "output"
    foreach ($update in $UpgradesList) {
        Write-Host "Installing $($update.Name) version $($update.Available)..."
        Log-Message "Installing $($update.Name) version $($update.Available)..." "output"
        $wingetCommand = "winget install --id `"$($update.Id)`" --version `"$($update.Available)`" --accept-package-agreements --accept-source-agreements"
        Log-Message $wingetCommand "winget input"
        Invoke-Expression $wingetCommand
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Successfully installed $($update.Name) version $($update.Available)." -ForegroundColor Green
            Log-Message "Successfully installed $($update.Name) version $($update.Available)." "success"
        }
        else {
            Write-Host "Failed to install $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" -ForegroundColor Red
            Log-Message "Failed to install $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" "error"
        }
    }
}

# Function to export updates to a text file
function Export-UpdateList {
    param (
        [string]$DirectoryPath,
        [array]$AvailableUpgrades
    )
    if ($AvailableUpgrades.Count -eq 0) {
        Write-Host "No updates available to export." -ForegroundColor Yellow
        Log-Message "No updates available to export." "output"
        return
    }

    # Ensure the directory exists
    if (-Not (Test-Path -Path $DirectoryPath)) {
        try {
            New-Item -ItemType Directory -Path $DirectoryPath -ErrorAction Stop | Out-Null
            Write-Host "Created directory: $DirectoryPath" -ForegroundColor Green
        }
        catch {
            Write-Host "Failed to create directory $DirectoryPath. Error: $_" -ForegroundColor Red
            return
        }
    }

    # Generate a file name with the current date and time
    $timestamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
    $fileName = "upgradeList_$timestamp.wuh"
    $filePath = Join-Path -Path $DirectoryPath -ChildPath $fileName

    try {
        # Create a header line
        $header = "Name,Id,Version,Available,Source"
        # Convert the updates to a CSV format string
        $csvContent = $AvailableUpgrades | ConvertTo-Csv -NoTypeInformation | Select-Object -Skip 1
        # Combine the header and CSV content
        $outputContent = @($header) + $csvContent
        # Write the content to the file
        $outputContent | Out-File -FilePath $filePath -Encoding UTF8
        Write-Host "Updates exported to $filePath" -ForegroundColor Green
        Log-Message "Updates exported to $filePath" "success"
    }
    catch {
        Write-Host "Failed to export updates. Error: $_" -ForegroundColor Red
        Log-Message "Failed to export updates. Error: $_" "error"
    }
}

# Function to download or install packages from a file
function Import-UpdateList {
    param (
        [string]$DirectoryPath
    )
    if (-Not (Test-Path -Path $DirectoryPath)) {
        Write-Host "Directory not found: $DirectoryPath" -ForegroundColor Red
        Log-Message "Directory not found: $DirectoryPath" "error"
        return
    }

    # Get all .wuh files in the directory
    $wuhFiles = Get-ChildItem -Path $DirectoryPath -Filter "*.wuh"
    if ($wuhFiles.Count -eq 0) {
        Write-Host "No .wuh files found in the directory." -ForegroundColor Yellow
        Log-Message "No .wuh files found in the directory." "output"
        return
    }

    # If multiple files exist, prompt the user to select one
    if ($wuhFiles.Count -gt 1) {
        Write-Host "Multiple .wuh files found. Please select one:"
        Log-Message "Multiple .wuh files found. Please select one:" "output"
        for ($i = 0; $i -lt $wuhFiles.Count; $i++) {
            Write-Host "$($i + 1). $($wuhFiles[$i].Name)"
            Log-Message "$($i + 1). $($wuhFiles[$i].Name)" "output"
        }
        $fileChoice = Read-Host "Enter the number of the file you want to use"
        Log-Message "User selected file number: $fileChoice" "input"
        if (-not [int]::TryParse($fileChoice, [ref]$null) -or $fileChoice -lt 1 -or $fileChoice -gt $wuhFiles.Count) {
            Write-Host "Invalid selection. Returning to main menu."
            Log-Message "Invalid selection. Returning to main menu." "error"
            return
        }
        $selectedFile = $wuhFiles[$fileChoice - 1].FullName
    }
    else {
        $selectedFile = $wuhFiles[0].FullName
    }

    # Import the CSV file
    $packages = Import-Csv -Path $selectedFile
    Log-Message "Imported packages from file: $selectedFile" "system"

    # Display the packages in a table
    Write-Host "Packages available in the file:"
    Log-Message "Packages available in the file:" "output"
    $packages | Format-Table -Property Name, Id, Version, Available, Source -AutoSize

    # Prompt the user to choose an action
    Write-Host "=============================="
    Write-Host " Package Options"
    Write-Host "=============================="
    Write-Host "d. Download packages"
    Write-Host "i. Install packages"
    Write-Host "m. Return to main menu"
    Write-Host "=============================="

    $choice = Read-Host "Please enter your choice (d, i, or m)"
    Log-Message "User choice: $choice" "input"
    if ($choice -eq 'd') {
        $defaultDownloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
        $downloadDir = Read-Host "Enter base download directory (default: $defaultDownloadDir)"
        Log-Message "User entered download directory: $downloadDir" "input"
        if ([string]::IsNullOrWhiteSpace($downloadDir)) {
            $downloadDir = $defaultDownloadDir
        }
        # Use the existing Download-OfflineInstallers function
        Download-OfflineInstallers -BaseDownloadDirectory $downloadDir -UpgradesList $packages
    }
    elseif ($choice -eq 'i') {
        Install-AllUpdates -UpgradesList $packages
    }
    elseif ($choice -eq 'm') {
        Write-Host "Returning to main menu."
        Log-Message "Returning to main menu." "output"
        return
    }
    else {
        Write-Host "Invalid choice. Returning to main menu."
        Log-Message "Invalid choice. Returning to main menu." "error"
    }
}

# Main script execution loop
while ($true) {
    Write-Host "=============================="
    Write-Host " Winget Update Helper Menu"
    Write-Host "=============================="
    Write-Host "1. Show available updates"
    Write-Host "2. Import updates from file"
    Write-Host "0. Exit"
    Write-Host "=============================="
    $choice = Read-Host "Please enter your choice (1, 2, or 0)"
    
    switch ($choice) {
        '1' {
            # Get raw output for display
            $rawOutput = List-WingetUpdates
            
            # Get updates as objects for further processing
            $updates = List-WingetUpdates -AsObject
            
            if ($updates) {
                Write-Host "`nUpdate Options:"
                Write-Host "d. Download offline installers"
                Write-Host "i. Install updates"
                Write-Host "e. Export updates to file"
                Write-Host "m. Return to main menu"
                
                $updateChoice = Read-Host "`nPlease enter your choice (d, i, e, or m)"
                
                switch ($updateChoice) {
                    'd' {
                        $downloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
                        Write-Host "Downloading installers to: $downloadDir"
                        Download-OfflineInstallers -BaseDownloadDirectory $downloadDir -UpgradesList $updates
                    }
                    'i' {
                        Install-AllUpdates -UpgradesList $updates
                    }
                    'e' {
                        $exportDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget\Export"
                        Export-UpdateList -DirectoryPath $exportDir -AvailableUpgrades $updates
                    }
                    'm' { continue }
                    default {
                        Write-Host "Invalid choice. Returning to main menu." -ForegroundColor Red
                    }
                }
            }
            else {
                Write-Host "No updates available." -ForegroundColor Yellow
            }
        }
        '2' {
            $directoryPath = Read-Host "Enter the directory path containing .wuh files"
            Log-Message "User entered directory path: $directoryPath" "input"
            Import-UpdateList -DirectoryPath $directoryPath
            Read-Host "Press Enter to return to the main menu..."
        }
        '0' {
            Write-Host "Exiting."
            Log-Message "Exiting." "output"
            exit 0
        }
        default {
            Write-Host "Invalid choice. Please try again." -ForegroundColor Red
            Log-Message "Invalid choice: $choice" "error"
        }
    }
}