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
function Download-UpdatesOffline {
    param (
        [string]$BaseDownloadDirectory
    )
    $updates = List-WingetUpdates
    foreach ($update in $updates) {
        $updateDir = Join-Path -Path $BaseDownloadDirectory -ChildPath $update.Id
        if (-Not (Test-Path -Path $updateDir)) {
            try {
                New-Item -ItemType Directory -Path $updateDir -ErrorAction Stop | Out-Null
            } catch {
                Write-Host "Failed to create directory $updateDir. Error: $_" -ForegroundColor Red
                continue
            }
        }
        
        # Check if the file already exists
        $existingFiles = Get-ChildItem -Path $updateDir -Filter "*.exe" -Recurse
        if ($existingFiles.Count -gt 0) {
            Write-Host "Files already exist for $($update.Name) in $updateDir. Skipping download." -ForegroundColor Yellow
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
    }
}

# Function to update and install all updates
function Install-AllUpdates {
    Write-Host "Upgrading all packages..."
    $updates = List-WingetUpdates
    foreach ($update in $updates) {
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

# Main script execution loop
while ($true) {
    Write-Host "=============================="
    Write-Host " Winget Update Helper Menu"
    Write-Host "=============================="
    Write-Host "1. Show available updates"
    Write-Host "2. Exit"
    Write-Host "=============================="

    $initialChoice = Read-Host "Please enter your choice (1 or 2)"
    if ($initialChoice -eq '2') {
        Write-Host "Exiting."
        break
    } elseif ($initialChoice -ne '1') {
        Write-Host "Invalid choice. Exiting."
        break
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
    Write-Host "d. Download updates offline"
    Write-Host "i. Install updates directly"
    Write-Host "=============================="

    $choice = Read-Host "Please enter your choice (d or i)"
    if ($choice -eq 'd') {
        $defaultDownloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
        $downloadDir = Read-Host "Enter base download directory (default: $defaultDownloadDir)"
        if ([string]::IsNullOrWhiteSpace($downloadDir)) {
            $downloadDir = $defaultDownloadDir
        }
        Download-UpdatesOffline -BaseDownloadDirectory $downloadDir
    } elseif ($choice -eq 'i') {
        Install-AllUpdates
    } else {
        Write-Host "Invalid choice. Returning to main menu."
    }

    # Pause before returning to the main menu
    Read-Host "Press Enter to return to the main menu..."
}