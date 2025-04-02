Import-Module -Name "$PSScriptRoot\Functions\FunctionsSerialization.psm1" -Function Export-UpdateList, Import-UpdateList
Import-Module -Name "$PSScriptRoot\Functions\FunctionsWinget.psm1" -Function Run-WingetUpgrade, Run-WingetUpgradeAll, Run-WingetDownload
Import-Module -Name "$PSScriptRoot\Functions\FunctionsUtilities.psm1" -Function Log-Message

# Function to get the actual Downloads folder path
function Get-DownloadsFolderPath {
    $shell = New-Object -ComObject Shell.Application
    $downloadsFolder = $shell.Namespace('shell:Downloads').Self.Path
    Log-Message "Downloads folder path: $downloadsFolder" "system"
    return $downloadsFolder
}

# Function to close and restart applications
function Manage-Applications {
    param (
        [string[]]$ApplicationsToClose
    )

    foreach ($app in $ApplicationsToClose) {
        try {
            # Attempt to close the application by process name or window title
            $process = Get-Process | Where-Object { $_.Name -eq $app -or $_.MainWindowTitle -like "*$app*" }
            if ($process) {
                Write-Host "Attempting to close $app..."
                Stop-Process -Id $process.Id -Force -ErrorAction Stop
                Write-Host "Successfully closed $app." -ForegroundColor Green
                Log-Message "Successfully closed $app." "system"
            } else {
                Write-Host "No running process found for $app." -ForegroundColor Yellow
                Log-Message "No running process found for $app." "info"
            }
        } catch {
            Write-Host "Failed to close $app. Error: $_" -ForegroundColor Red
            Log-Message "Failed to close $app. Error: $_" "error"
        }
    }

    # Prompt user to restart applications
    $restartChoice = Read-Host "Do you want to restart the closed applications? (y/n)"
    if ($restartChoice -eq 'y') {
        foreach ($app in $ApplicationsToClose) {
            try {
                # Attempt to restart the application
                Write-Host "Attempting to restart $app..."
                Start-Process -FilePath "$app.exe" -ErrorAction Stop
                Write-Host "Successfully restarted $app." -ForegroundColor Green
                Log-Message "Successfully restarted $app." "system"
            } catch {
                Write-Host "Failed to restart $app. Error: $_" -ForegroundColor Red
                Log-Message "Failed to restart $app. Error: $_" "error"
            }
        }
    }
}

# Example usage within the Install-Dependencies function
function Install-Dependencies {
    param (
        [string]$BaseDirectory
    )

    # Determine the current system architecture
    $architecture = if ([System.Environment]::Is64BitOperatingSystem) {
        if ([System.Environment]::Is64BitProcess) { "x64" } else { "x86" }
    } else {
        "x86"
    }

    Write-Host "Detected system architecture: $architecture"
    Log-Message "Detected system architecture: $architecture" "system"

    # Iterate through each subdirectory in the base directory
    $subdirectories = Get-ChildItem -Path $BaseDirectory -Directory
    foreach ($subdir in $subdirectories) {
        $dependenciesDir = Join-Path -Path $subdir.FullName -ChildPath "Dependencies"
        if (-Not (Test-Path -Path $dependenciesDir)) {
            Write-Host "No dependencies directory found in $($subdir.FullName)." -ForegroundColor Yellow
            Log-Message "No dependencies directory found in $($subdir.FullName)." "output"
            continue
        }

        $dependencyFiles = Get-ChildItem -Path $dependenciesDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".zip", ".appx" }
        if ($dependencyFiles.Count -eq 0) {
            Write-Host "No dependency files found in $dependenciesDir." -ForegroundColor Yellow
            Log-Message "No dependency files found in $dependenciesDir." "output"
            continue
        }

        foreach ($file in $dependencyFiles) {
            if ($file.Extension -eq ".zip") {
                # Extract ZIP file
                $extractPath = Join-Path -Path $dependenciesDir -ChildPath "Extracted_$($file.BaseName)"
                Expand-Archive -Path $file.FullName -DestinationPath $extractPath -Force

                # Recursively search for the architecture-specific folder
                $archSpecificPath = Get-ChildItem -Path $extractPath -Recurse -Directory | Where-Object { $_.Name -eq $architecture } | Select-Object -First 1
                if (-Not $archSpecificPath) {
                    Write-Host "No architecture-specific folder found for $architecture in $extractPath." -ForegroundColor Yellow
                    Log-Message "No architecture-specific folder found for $architecture in $extractPath." "output"
                    continue
                }

                Write-Host "Found architecture-specific folder: $($archSpecificPath.FullName)"
                Log-Message "Found architecture-specific folder: $($archSpecificPath.FullName)" "debug"

                $filesToInstall = Get-ChildItem -Path $archSpecificPath.FullName -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".appx" }
            } else {
                $filesToInstall = @($file)
            }

            foreach ($installFile in $filesToInstall) {
                Write-Host "Preparing to install dependency: $($installFile.FullName)"
                Log-Message "Preparing to install dependency: $($installFile.FullName)" "debug"
                $installCommand = ""
                $process = $null
                switch ($installFile.Extension) {
                    ".msi" { $process = Start-Process -FilePath "msiexec" -ArgumentList "/i `"$($installFile.FullName)`" /quiet /norestart" -Wait -PassThru }
                    ".exe" { $process = Start-Process -FilePath $installFile.FullName -ArgumentList "/VERYSILENT", "/SILENT", "/quiet", "/norestart" -Wait -PassThru }
                    ".msix" {
                        try {
                            Add-AppxPackage -Path $installFile.FullName -ErrorAction Stop
                            $process = @{ ExitCode = 0 }
                        } catch {
                            Write-Host "Error during installation of $($installFile.Name). Error: $_" -ForegroundColor Red
                            Log-Message "Error during installation of $($installFile.Name). Error: $_" "error"
                            $process = @{ ExitCode = 1 }
                        }
                    }
                    ".appx" {
                        try {
                            Add-AppxPackage -Path $installFile.FullName -ErrorAction Stop
                            $process = @{ ExitCode = 0 }
                        } catch {
                            $errorMessage = $_.Exception.Message
                            if ($errorMessage -match "A higher version of this package is already installed") {
                                Write-Host "Skipping installation of $($installFile.Name) as a higher version is already installed." -ForegroundColor Yellow
                                Log-Message "Skipping installation of $($installFile.Name) as a higher version is already installed." "info"
                                continue
                            } elseif ($errorMessage -match "resources it modifies are currently in use") {
                                Write-Host "Cannot install $($installFile.Name) because resources are in use. Please close the relevant applications." -ForegroundColor Yellow
                                Log-Message "Cannot install $($installFile.Name) because resources are in use." "warning"
                                # Example list of applications to close
                                $appsToClose = @("YourPhone", "WidgetsPlatformRuntime")
                                Manage-Applications -ApplicationsToClose $appsToClose
                                continue
                            } elseif ($errorMessage -match "package targets the wrong processor architecture") {
                                Write-Host "Skipping installation of $($installFile.Name) due to architecture mismatch." -ForegroundColor Yellow
                                Log-Message "Skipping installation of $($installFile.Name) due to architecture mismatch." "info"
                                continue
                            } else {
                                Write-Host "Error during installation of $($installFile.Name). Error: $_" -ForegroundColor Red
                                Log-Message "Error during installation of $($installFile.Name). Error: $_" "error"
                                $process = @{ ExitCode = 1 }
                            }
                        }
                    }
                }

                if ($process) {
                    Write-Host "Installing dependency $($installFile.Name)..."
                    Log-Message "Installing dependency $($installFile.Name)..." "output"
                    if ($process.ExitCode -eq 0) {
                        Write-Host "Successfully installed dependency $($installFile.Name)." -ForegroundColor Green
                        Log-Message "Successfully installed dependency $($installFile.Name)." "success"
                    } else {
                        Write-Host "Failed to install dependency $($installFile.Name). Exit code: $($process.ExitCode)" -ForegroundColor Red
                        Log-Message "Failed to install dependency $($installFile.Name). Exit code: $($process.ExitCode)" "error"
                    }
                }
            }
        }
    }
}

# Function to install offline installers from a specified directory using a single gsudo session
function Install-OfflineInstallers {
    param (
        [string]$BaseDirectory
    )

    Write-Host "Installing files from $BaseDirectory..."
    Log-Message "Installing files from $BaseDirectory..." "output"

    # Import the Appx module to ensure Add-AppxPackage is available
    try {
        Import-Module -Name Appx -UseWindowsPowerShell -ErrorAction Stop
        Write-Host "Successfully imported Appx module." -ForegroundColor Green
        Log-Message "Successfully imported Appx module." "system"
    } catch {
        Write-Host "Failed to import Appx module. Add-AppxPackage may not be supported." -ForegroundColor Yellow
        Log-Message "Failed to import Appx module. Add-AppxPackage may not be supported." "error"
    }

    # Install dependencies first
    Install-Dependencies -BaseDirectory $BaseDirectory

    # Function to install a single file
    function Install-File {
        param (
            [System.IO.FileInfo]$File
        )

        $installCommand = ""
        $process = $null
        switch ($File.Extension.ToLower()) {
            ".msi" {
                $process = Start-Process -FilePath "msiexec" -ArgumentList "/i `"$($File.FullName)`" /quiet /norestart" -Wait -PassThru
            }
            ".exe" {
                $process = Start-Process -FilePath $File.FullName -ArgumentList "/VERYSILENT", "/SILENT", "/quiet", "/norestart" -Wait -PassThru
            }
            ".msix" {
                try {
                    Add-AppxPackage -Path $File.FullName
                    $process = @{ ExitCode = 0 }
                } catch {
                    $process = @{ ExitCode = 1 }
                }
            }
        }

        if ($process) {
            Write-Host "Installing $($File.Name)..."
            Log-Message "Installing $($File.Name)..." "output"
            if ($process.ExitCode -eq 0) {
                Write-Host "Successfully installed $($File.Name)." -ForegroundColor Green
                Log-Message "Successfully installed $($File.Name)." "success"
            } else {
                Write-Host "Failed to install $($File.Name). Exit code: $($process.ExitCode)" -ForegroundColor Red
                Log-Message "Failed to install $($File.Name). Exit code: $($process.ExitCode)" "error"
            }
        }
    }

    # Function to process files in a directory
    function Process-Directory {
        param (
            [string]$Directory
        )

        $files = Get-ChildItem -Path $Directory -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".zip" }
        $processedFiles = @{}
        foreach ($file in $files) {
            if ($processedFiles.ContainsKey($file.FullName)) {
                continue
            }
            $processedFiles[$file.FullName] = $true

            if ($file.Extension -eq ".zip") {
                # Extract ZIP file
                $extractPath = Join-Path -Path $file.DirectoryName -ChildPath "Extracted_$($file.BaseName)"
                Expand-Archive -Path $file.FullName -DestinationPath $extractPath -Force
                Process-Directory -Directory $extractPath
            } else {
                Install-File -File $file
            }
        }
    }

    # Start processing the base directory
    Process-Directory -Directory $BaseDirectory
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

    $updates = Run-WingetUpgrade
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
    Write-Host "1. Install updates"
    Write-Host "2. Download offline updates"
    Write-Host "3. Export updates to file"
    Write-Host "0. Return to main menu"
    Write-Host "=============================="

    $choice = Read-Host "Please enter your choice (1, 2, 3, or 4)"
    Log-Message "User choice: $choice" "input"
    $defaultDownloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
    if ($choice -eq '1') {
        Run-WingetUpgradeAll -UpgradesList $updates
    } elseif ($choice -eq '2') {
        $downloadDir = Read-Host "Enter base download directory (default: $defaultDownloadDir)"
        Log-Message "User entered download directory: $downloadDir" "input"
        if ([string]::IsNullOrWhiteSpace($downloadDir)) {
            $downloadDir = $defaultDownloadDir
        }
        Run-WingetDownload -BaseDownloadDirectory $downloadDir -UpgradesList $updates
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