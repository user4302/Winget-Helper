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
    Write-Host "Checking for available updates..."
    Log-Message "Checking for available updates..." "output"
    $wingetOutput = winget upgrade
    Log-Message $wingetOutput "winget output"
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
            } catch {
                Write-Host "Failed to create directory $updateDir. Error: $_" -ForegroundColor Red
                Log-Message "Failed to create directory $updateDir. Error: $_" "error"
                continue
            }
        }
        
        # Check if the main installer file already exists
        $existingFiles = Get-ChildItem -Path $updateDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".zip" }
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
        } else {
            Write-Host "Failed to download $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" -ForegroundColor Red
            Log-Message "Failed to download $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" "error"
        }

        # Check for dependencies and skip if they already exist
        $dependenciesDir = Join-Path -Path $updateDir -ChildPath "Dependencies"
        if (Test-Path -Path $dependenciesDir) {
            $existingDependencies = Get-ChildItem -Path $dependenciesDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".zip" }
            if ($existingDependencies.Count -gt 0) {
                Write-Host "Dependencies already exist for $($update.Name) in $dependenciesDir. Skipping dependency download." -ForegroundColor Yellow
                Log-Message "Dependencies already exist for $($update.Name) in $dependenciesDir. Skipping dependency download." "output"
                continue
            }
        }
    }
}

# Function to install dependencies from the Dependencies folder
function Install-Dependencies {
    param (
        [string]$BaseDirectory
    )
    $dependenciesDir = Join-Path -Path $BaseDirectory -ChildPath "Dependencies"
    if (-Not (Test-Path -Path $dependenciesDir)) {
        Write-Host "No dependencies directory found at $dependenciesDir." -ForegroundColor Yellow
        Log-Message "No dependencies directory found at $dependenciesDir." "output"
        return
    }

    $dependencyFiles = Get-ChildItem -Path $dependenciesDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".zip" }
    if ($dependencyFiles.Count -eq 0) {
        Write-Host "No dependency files found in $dependenciesDir." -ForegroundColor Yellow
        Log-Message "No dependency files found in $dependenciesDir." "output"
        return
    }

    foreach ($file in $dependencyFiles) {
        if ($file.Extension -eq ".zip") {
            # Extract ZIP file
            $extractPath = Join-Path -Path $dependenciesDir -ChildPath "Extracted"
            Expand-Archive -Path $file.FullName -DestinationPath $extractPath -Force
            $filesToInstall = Get-ChildItem -Path $extractPath -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
        } else {
            $filesToInstall = @($file)
        }

        foreach ($installFile in $filesToInstall) {
            Write-Host "Installing dependency: $($installFile.Name)..."
            Log-Message "Installing dependency: $($installFile.Name)..." "output"
            $installCommand = ""
            switch ($installFile.Extension) {
                ".msi" { $installCommand = "msiexec /i `"$($installFile.FullName)`" /quiet /norestart" }
                ".exe" { $installCommand = "`"$($installFile.FullName)`" /S /quiet /norestart" }
                ".msix" { $installCommand = "Add-AppxPackage -Path `"$($installFile.FullName)`"" }
            }

            if ($installCommand -ne "") {
                try {
                    Invoke-Expression $installCommand
                    if ($LASTEXITCODE -eq 0) {
                        Write-Host "Successfully installed dependency: $($installFile.Name)." -ForegroundColor Green
                        Log-Message "Successfully installed dependency: $($installFile.Name)." "success"
                    } else {
                        Write-Host "Failed to install dependency: $($installFile.Name). Exit code: $LASTEXITCODE" -ForegroundColor Red
                        Log-Message "Failed to install dependency: $($installFile.Name). Exit code: $LASTEXITCODE" "error"
                    }
                } catch {
                    Write-Host "Error during installation of dependency: $($installFile.Name). Error: $_" -ForegroundColor Red
                    Log-Message "Error during installation of dependency: $($installFile.Name). Error: $_" "error"
                }
            }
        }
    }
}

# Function to install both updates and dependencies
function Install-UpdatesAndDependencies {
    param (
        [array]$UpgradesList,
        [string]$BaseDirectory
    )
    Write-Host "Installing updates..."
    Log-Message "Installing updates..." "output"
    foreach ($update in $UpgradesList) {
        Write-Host "Installing $($update.Name) version $($update.Available)..."
        Log-Message "Installing $($update.Name) version $($update.Available)..." "output"
        
        # Check for the update file type and install accordingly
        $updateDir = Join-Path -Path $BaseDirectory -ChildPath $update.Id
        $updateFiles = Get-ChildItem -Path $updateDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".zip" }
        
        foreach ($file in $updateFiles) {
            if ($file.Extension -eq ".zip") {
                # Extract ZIP file
                $extractPath = Join-Path -Path $updateDir -ChildPath "Extracted"
                Expand-Archive -Path $file.FullName -DestinationPath $extractPath -Force
                $filesToInstall = Get-ChildItem -Path $extractPath -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
            } else {
                $filesToInstall = @($file)
            }

            foreach ($installFile in $filesToInstall) {
                Write-Host "Installing $($installFile.Name)..."
                Log-Message "Installing $($installFile.Name)..." "output"
                $installCommand = ""
                switch ($installFile.Extension) {
                    ".msi" { $installCommand = "msiexec /i `"$($installFile.FullName)`" /quiet /norestart" }
                    ".exe" { $installCommand = "`"$($installFile.FullName)`" /S /quiet /norestart" }
                    ".msix" { $installCommand = "Add-AppxPackage -Path `"$($installFile.FullName)`"" }
                }

                if ($installCommand -ne "") {
                    try {
                        Invoke-Expression $installCommand
                        if ($LASTEXITCODE -eq 0) {
                            Write-Host "Successfully installed $($installFile.Name)." -ForegroundColor Green
                            Log-Message "Successfully installed $($installFile.Name)." "success"
                        } else {
                            Write-Host "Failed to install $($installFile.Name). Exit code: $LASTEXITCODE" -ForegroundColor Red
                            Log-Message "Failed to install $($installFile.Name). Exit code: $LASTEXITCODE" "error"
                        }
                    } catch {
                        Write-Host "Error during installation of $($installFile.Name). Error: $_" -ForegroundColor Red
                        Log-Message "Error during installation of $($installFile.Name). Error: $_" "error"
                    }
                }
            }
        }

        # Install dependencies for each update
        Install-Dependencies -BaseDirectory $updateDir
    }
}


# Function to install offline installers from a specified directory
function Install-OfflineInstallers {
    param (
        [string]$BaseDirectory
    )
    Write-Host "Installing offline installers from $BaseDirectory..."
    Log-Message "Installing offline installers from $BaseDirectory..." "output"

    # Generate a list of files to install
    $filesToInstall = Get-ChildItem -Path $BaseDirectory -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".zip" }

    foreach ($file in $filesToInstall) {
        if ($file.Extension -eq ".zip") {
            # Extract ZIP file
            $extractPath = Join-Path -Path $BaseDirectory -ChildPath "Extracted"
            Expand-Archive -Path $file.FullName -DestinationPath $extractPath -Force
            $extractedFiles = Get-ChildItem -Path $extractPath -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi" }
        } else {
            $extractedFiles = @($file)
        }

        foreach ($installFile in $extractedFiles) {
            Write-Host "Installing $($installFile.Name)..."
            Log-Message "Installing $($installFile.Name)..." "output"
            $installCommand = ""
            switch ($installFile.Extension) {
                ".msi" { $installCommand = "msiexec /i `"$($installFile.FullName)`" /quiet /norestart" }
                ".exe" { $installCommand = "`"$($installFile.FullName)`" /S /quiet /norestart" }
                ".msix" {
                    # Check if the platform supports Add-AppxPackage
                    if (Get-Command Add-AppxPackage -ErrorAction SilentlyContinue) {
                        $installCommand = "Add-AppxPackage -Path `"$($installFile.FullName)`""
                    } else {
                        Write-Host "Add-AppxPackage is not supported on this platform." -ForegroundColor Yellow
                        Log-Message "Add-AppxPackage is not supported on this platform." "error"
                        continue
                    }
                }
            }

            if ($installCommand -ne "") {
                try {
                    Invoke-Expression $installCommand
                    if ($LASTEXITCODE -eq 0) {
                        Write-Host "Successfully installed $($installFile.Name)." -ForegroundColor Green
                        Log-Message "Successfully installed $($installFile.Name)." "success"
                    } else {
                        Write-Host "Failed to install $($installFile.Name). Exit code: $LASTEXITCODE" -ForegroundColor Red
                        Log-Message "Failed to install $($installFile.Name). Exit code: $LASTEXITCODE" "error"
                    }
                } catch {
                    Write-Host "Error during installation of $($installFile.Name). Error: $_" -ForegroundColor Red
                    Log-Message "Error during installation of $($installFile.Name). Error: $_" "error"
                }
            }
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
        Log-Message "Updates exported to $filePath" "success"
    } catch {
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
    } else {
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
    } elseif ($choice -eq 'i') {
        $baseDirectory = Read-Host "Enter the base directory path for updates"
        Log-Message "User entered base directory path: $baseDirectory" "input"
        Install-UpdatesAndDependencies -UpgradesList $packages -BaseDirectory $baseDirectory
    } elseif ($choice -eq 'm') {
        Write-Host "Returning to main menu."
        Log-Message "Returning to main menu." "output"
        return
    } else {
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
    Write-Host "3. Install offline updates"
    Write-Host "0. Exit"
    Write-Host "=============================="

    $initialChoice = Read-Host "Please enter your choice (1, 2, 3, or 0)"
    Log-Message "User initial choice: $initialChoice" "input"
    if ($initialChoice -eq '0') {
        Write-Host "Exiting."
        Log-Message "Exiting." "output"
        break
    } elseif ($initialChoice -eq '2') {
        $directoryPath = Read-Host "Enter the directory path containing .wuh files"
        Log-Message "User entered directory path: $directoryPath" "input"
        Import-UpdateList -DirectoryPath $directoryPath
        Read-Host "Press Enter to return to the main menu..."
        continue
    } elseif ($initialChoice -eq '3') {
        $baseDirectory = Read-Host "Enter the base directory path for offline updates"
        Log-Message "User entered base directory path: $baseDirectory" "input"
        Install-OfflineInstallers -BaseDirectory $baseDirectory
        Read-Host "Press Enter to return to the main menu..."
        continue
    } elseif ($initialChoice -ne '1') {
        Write-Host "Invalid choice. Returning to main menu."
        Log-Message "Invalid choice. Returning to main menu." "error"
        continue
    }

    $updates = List-WingetUpdates
    if ($updates.Count -eq 0) {
        Write-Host "No updates available." -ForegroundColor Green
        Log-Message "No updates available." "output"
        Read-Host "Press Enter to return to the main menu..."
        continue
    }

    Write-Host "Available updates:"
    Log-Message "Available updates:" "output"
    $updates | Format-Table -Property Name, Id, Version, Available, Source -AutoSize

    Write-Host "=============================="
    Write-Host " Update Options"
    Write-Host "=============================="
    Write-Host "1. Download and install updates"
    Write-Host "2. Download offline updates"
    Write-Host "3. Export updates to file"
    Write-Host "0. Return to main menu"
    Write-Host "=============================="

    $choice = Read-Host "Please enter your choice (1, 2, 3, or 4)"
    Log-Message "User choice: $choice" "input"
    $defaultDownloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
    if ($choice -eq '1') {
        $baseDirectory = Read-Host "Enter the base directory path for updates and dependencies"
        Log-Message "User entered base directory path: $baseDirectory" "input"
        Install-UpdatesAndDependencies -UpgradesList $updates -BaseDirectory $baseDirectory
    } elseif ($choice -eq '2') {
        $downloadDir = Read-Host "Enter base download directory (default: $defaultDownloadDir)"
        Log-Message "User entered download directory: $downloadDir" "input"
        if ([string]::IsNullOrWhiteSpace($downloadDir)) {
            $downloadDir = $defaultDownloadDir
        }
        Download-OfflineInstallers -BaseDownloadDirectory $downloadDir -UpgradesList $updates
    } elseif ($choice -eq '3') {
        $exportDir = Read-Host "Enter the directory path to export updates (default: $defaultDownloadDir)"
        Log-Message "User entered export directory: $exportDir" "input"
        if ([string]::IsNullOrWhiteSpace($exportDir)) {
            $exportDir = $defaultDownloadDir
        }
        Export-UpdateList -DirectoryPath $exportDir -AvailableUpgrades $updates
    } elseif ($choice -eq '0') {
        Write-Host "Returning to main menu."
        Log-Message "Returning to main menu." "output"
        continue
    } else {
        Write-Host "Invalid choice. Returning to main menu."
        Log-Message "Invalid choice. Returning to main menu." "error"
    }

    # Pause before returning to the main menu
    Read-Host "Press Enter to return to the main menu..."
}