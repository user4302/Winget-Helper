# Function to list available updates
function List-WingetUpdates {
    Write-Host "Checking for available updates..."
    $wingetOutput = winget upgrade
    $filteredOutput = $wingetOutput | Where-Object { 
            $_ -notmatch "Γûê" -and 
            $_ -notmatch "Failed in attempting to" -and 
            $_ -notmatch "^Name\s+Id\s+Version\s+Available\s+Source$" -and
            $_ -notmatch "The following packages have an upgrade available" -and 
            $_ -notmatch "^\d+\s+package\(s\)\s+have\s+version\s+numbers\s+that\s+cannot\s+be\s+determined.\s+Use\s+--include-unknown\s+to\s+see\s+all\s+results\.$"
        } | Select-String -Pattern "^\s*(.+?)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s*$" | ForEach-Object {
        if ($_ -match "^\s*(.+?)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s*$") {
            [PSCustomObject]@{
                Name = $matches[1]
                Id = $matches[2]
                Version = $matches[3]
                Available = $matches[4]
                Source = $matches[5]
            }
        }
    }

    # Filter out lines after the specific text
    $endIndex = $wingetOutput.IndexOf("The following packages have an upgrade available, but require explicit targeting for upgrade:")
    if ($endIndex -ne -1) {
        $filteredOutput = $filteredOutput | Where-Object { $_.LineNumber -lt $endIndex }
    }

    return $filteredOutput
}

# Function to get the actual Downloads folder path
function Get-DownloadsFolderPath {
    $shell = New-Object -ComObject Shell.Application
    $downloadsFolder = $shell.Namespace('shell:Downloads').Self.Path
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
            } catch {
                Write-Host "Failed to create directory $updateDir. Error: $_" -ForegroundColor Red
                continue
            }
        }
        
        # Check if the main installer file already exists
        $existingFiles = Get-ChildItem -Path $updateDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
        if ($existingFiles.Count -gt 0) {
            Write-Host "`nFiles already exist for $($update.Name) in $updateDir. Skipping download." -ForegroundColor Yellow
            continue
        }

        Write-Host "`nDownloading $($update.Name) version $($update.Available) to $updateDir..."
        $wingetCommand = "winget download --id `"$($update.Id)`" --version `"$($update.Available)`" --download-directory `"$updateDir`""
        Invoke-Expression $wingetCommand
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Successfully downloaded $($update.Name) version $($update.Available)." -ForegroundColor Green
        } else {
            Write-Host "Failed to download $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" -ForegroundColor Red
        }

        # Check for dependencies and skip if they already exist
        $dependenciesDir = Join-Path -Path $updateDir -ChildPath "Dependencies"
        if (Test-Path -Path $dependenciesDir) {
            $existingDependencies = Get-ChildItem -Path $dependenciesDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
            if ($existingDependencies.Count -gt 0) {
                Write-Host "Dependencies already exist for $($update.Name) in $dependenciesDir. Skipping dependency download." -ForegroundColor Yellow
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
    foreach ($update in $UpgradesList) {
        Write-Host "Installing $($update.Name) version $($update.Available)..."
        $wingetCommand = "winget install --id `"$($update.Id)`" --version `"$($update.Available)`" --accept-package-agreements --accept-source-agreements"
        Invoke-Expression $wingetCommand
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Successfully installed $($update.Name) version $($update.Available)." -ForegroundColor Green
        } else {
            Write-Host "Failed to install $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" -ForegroundColor Red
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
        return
    }

    # Ensure the directory exists
    if (-Not (Test-Path -Path $DirectoryPath)) {
        try {
            New-Item -ItemType Directory -Path $DirectoryPath -ErrorAction Stop | Out-Null
            Write-Host "Created directory: $DirectoryPath" -ForegroundColor Green
        } catch {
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
    } catch {
        Write-Host "Failed to export updates. Error: $_" -ForegroundColor Red
    }
}

# Function to download or install packages from a file
function Import-UpdateList {
    param (
        [string]$DirectoryPath
    )
    if (-Not (Test-Path -Path $DirectoryPath)) {
        Write-Host "Directory not found: $DirectoryPath" -ForegroundColor Red
        return
    }

    # Get all .wuh files in the directory
    $wuhFiles = Get-ChildItem -Path $DirectoryPath -Filter "*.wuh"
    if ($wuhFiles.Count -eq 0) {
        Write-Host "No .wuh files found in the directory." -ForegroundColor Yellow
        return
    }

    # If multiple files exist, prompt the user to select one
    if ($wuhFiles.Count -gt 1) {
        Write-Host "Multiple .wuh files found. Please select one:"
        for ($i = 0; $i -lt $wuhFiles.Count; $i++) {
            Write-Host "$($i + 1). $($wuhFiles[$i].Name)"
        }
        $fileChoice = Read-Host "Enter the number of the file you want to use"
        if (-not [int]::TryParse($fileChoice, [ref]$null) -or $fileChoice -lt 1 -or $fileChoice -gt $wuhFiles.Count) {
            Write-Host "Invalid selection. Returning to main menu."
            return
        }
        $selectedFile = $wuhFiles[$fileChoice - 1].FullName
    } else {
        $selectedFile = $wuhFiles[0].FullName
    }

    # Import the CSV file
    $packages = Import-Csv -Path $selectedFile

    # Display the packages in a table
    Write-Host "Packages available in the file:"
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
    if ($choice -eq 'd') {
        $defaultDownloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
        $downloadDir = Read-Host "Enter base download directory (default: $defaultDownloadDir)"
        if ([string]::IsNullOrWhiteSpace($downloadDir)) {
            $downloadDir = $defaultDownloadDir
        }
        # Use the existing Download-OfflineInstallers function
        Download-OfflineInstallers -BaseDownloadDirectory $downloadDir -UpgradesList $packages
    } elseif ($choice -eq 'i') {
        Install-AllUpdates -UpgradesList $packages
    } elseif ($choice -eq 'm') {
        Write-Host "Returning to main menu."
        return
    } else {
        Write-Host "Invalid choice. Returning to main menu."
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

    $initialChoice = Read-Host "Please enter your choice (1, 2, or 0)"
    if ($initialChoice -eq '0') {
        Write-Host "Exiting."
        break
    } elseif ($initialChoice -eq '2') {
        $directoryPath = Read-Host "Enter the directory path containing .wuh files"
        Import-UpdateList -DirectoryPath $directoryPath
        Read-Host "Press Enter to return to the main menu..."
        continue
    } elseif ($initialChoice -ne '1') {
        Write-Host "Invalid choice. Returning to main menu."
        continue
    }

    $updates = List-WingetUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available." -ForegroundColor Green
        Read-Host "Press Enter to return to the main menu..."
        continue
    }

    Write-Host "Available updates:"
    $updates | Format-Table -Property Name, Id, Version, Available, Source -AutoSize

    Write-Host "=============================="
    Write-Host " Update Options"
    Write-Host "=============================="
    Write-Host "d. Download offline installers"
    Write-Host "i. Install updates"
    Write-Host "e. Export updates to file"
    Write-Host "m. Return to main menu"
    Write-Host "=============================="

    $choice = Read-Host "Please enter your choice (d, i, e, or m)"
    $defaultDownloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
    if ($choice -eq 'd') {
        $downloadDir = Read-Host "Enter base download directory (default: $defaultDownloadDir)"
        if ([string]::IsNullOrWhiteSpace($downloadDir)) {
            $downloadDir = $defaultDownloadDir
        }
        Download-OfflineInstallers -BaseDownloadDirectory $downloadDir -UpgradesList $updates
    } elseif ($choice -eq 'i') {
        Install-AllUpdates -UpgradesList $updates
    } elseif ($choice -eq 'e') {
        $exportDir = Read-Host "Enter the directory path to export updates (default: $defaultDownloadDir)"
        if ([string]::IsNullOrWhiteSpace($exportDir)) {
            $exportDir = $defaultDownloadDir
        }
        Export-UpdateList -DirectoryPath $exportDir -AvailableUpgrades $updates
    } elseif ($choice -eq 'm') {
        Write-Host "Returning to main menu."
        continue
    } else {
        Write-Host "Invalid choice. Returning to main menu."
    }

    # Pause before returning to the main menu
    Read-Host "Press Enter to return to the main menu..."
}