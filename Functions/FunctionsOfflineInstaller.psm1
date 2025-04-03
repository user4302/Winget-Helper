# Function to close and restart applications
function Resolve-Applications {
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
                Write-Log "Successfully closed $app." "system"
            } else {
                Write-Host "No running process found for $app." -ForegroundColor Yellow
                Write-Log "No running process found for $app." "info"
            }
        } catch {
            Write-Host "Failed to close $app. Error: $_" -ForegroundColor Red
            Write-Log "Failed to close $app. Error: $_" "error"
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
                Write-Log "Successfully restarted $app." "system"
            } catch {
                Write-Host "Failed to restart $app. Error: $_" -ForegroundColor Red
                Write-Log "Failed to restart $app. Error: $_" "error"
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
    Write-Log "Detected system architecture: $architecture" "system"

    # Iterate through each subdirectory in the base directory
    $subdirectories = Get-ChildItem -Path $BaseDirectory -Directory
    foreach ($subdir in $subdirectories) {
        $dependenciesDir = Join-Path -Path $subdir.FullName -ChildPath "Dependencies"
        if (-Not (Test-Path -Path $dependenciesDir)) {
            Write-Host "No dependencies directory found in $($subdir.FullName)." -ForegroundColor Yellow
            Write-Log "No dependencies directory found in $($subdir.FullName)." "output"
            continue
        }

        $dependencyFiles = Get-ChildItem -Path $dependenciesDir -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".zip", ".appx" }
        if ($dependencyFiles.Count -eq 0) {
            Write-Host "No dependency files found in $dependenciesDir." -ForegroundColor Yellow
            Write-Log "No dependency files found in $dependenciesDir." "output"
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
                    Write-Log "No architecture-specific folder found for $architecture in $extractPath." "output"
                    continue
                }

                Write-Host "Found architecture-specific folder: $($archSpecificPath.FullName)"
                Write-Log "Found architecture-specific folder: $($archSpecificPath.FullName)" "debug"

                $filesToInstall = Get-ChildItem -Path $archSpecificPath.FullName -Recurse | Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".appx" }
            } else {
                $filesToInstall = @($file)
            }

            foreach ($installFile in $filesToInstall) {
                Write-Host "Preparing to install dependency: $($installFile.FullName)"
                Write-Log "Preparing to install dependency: $($installFile.FullName)" "debug"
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
                            Write-Log "Error during installation of $($installFile.Name). Error: $_" "error"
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
                                Write-Log "Skipping installation of $($installFile.Name) as a higher version is already installed." "info"
                                continue
                            } elseif ($errorMessage -match "resources it modifies are currently in use") {
                                Write-Host "Cannot install $($installFile.Name) because resources are in use. Please close the relevant applications." -ForegroundColor Yellow
                                Write-Log "Cannot install $($installFile.Name) because resources are in use." "warning"
                                # Example list of applications to close
                                $appsToClose = @("YourPhone", "WidgetsPlatformRuntime")
                                Resolve-Applications -ApplicationsToClose $appsToClose
                                continue
                            } elseif ($errorMessage -match "package targets the wrong processor architecture") {
                                Write-Host "Skipping installation of $($installFile.Name) due to architecture mismatch." -ForegroundColor Yellow
                                Write-Log "Skipping installation of $($installFile.Name) due to architecture mismatch." "info"
                                continue
                            } else {
                                Write-Host "Error during installation of $($installFile.Name). Error: $_" -ForegroundColor Red
                                Write-Log "Error during installation of $($installFile.Name). Error: $_" "error"
                                $process = @{ ExitCode = 1 }
                            }
                        }
                    }
                }

                if ($process) {
                    Write-Host "Installing dependency $($installFile.Name)..."
                    Write-Log "Installing dependency $($installFile.Name)..." "output"
                    if ($process.ExitCode -eq 0) {
                        Write-Host "Successfully installed dependency $($installFile.Name)." -ForegroundColor Green
                        Write-Log "Successfully installed dependency $($installFile.Name)." "success"
                    } else {
                        Write-Host "Failed to install dependency $($installFile.Name). Exit code: $($process.ExitCode)" -ForegroundColor Red
                        Write-Log "Failed to install dependency $($installFile.Name). Exit code: $($process.ExitCode)" "error"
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
    Write-Log "Installing files from $BaseDirectory..." "output"

    # Import the Appx module to ensure Add-AppxPackage is available
    try {
        Import-Module -Name Appx -UseWindowsPowerShell -ErrorAction Stop
        Write-Host "Successfully imported Appx module." -ForegroundColor Green
        Write-Log "Successfully imported Appx module." "system"
    } catch {
        Write-Host "Failed to import Appx module. Add-AppxPackage may not be supported." -ForegroundColor Yellow
        Write-Log "Failed to import Appx module. Add-AppxPackage may not be supported." "error"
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
            Write-Log "Installing $($File.Name)..." "output"
            if ($process.ExitCode -eq 0) {
                Write-Host "Successfully installed $($File.Name)." -ForegroundColor Green
                Write-Log "Successfully installed $($File.Name)." "success"
            } else {
                Write-Host "Failed to install $($File.Name). Exit code: $($process.ExitCode)" -ForegroundColor Red
                Write-Log "Failed to install $($File.Name). Exit code: $($process.ExitCode)" "error"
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

Export-ModuleMember -Function Install-OfflineInstallers, Install-Dependencies, Resolve-Applications