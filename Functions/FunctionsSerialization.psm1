Import-Module -Name "$PSScriptRoot\Functions\FunctionsUtilities.psm1" -Function Log-Message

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
        # Use the existing Run-WingetDownload function
        Run-WingetDownload -BaseDownloadDirectory $downloadDir -UpgradesList $packages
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

Export-ModuleMember -Function Export-UpdateList, Import-UpdateList