Import-Module -Name "$PSScriptRoot\Functions\FunctionsUtilities.psm1" -Function Log-Message

# Function to list available updates
function Run-WingetUpgrade {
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

# Function to update and install all updates
function Run-WingetUpgradeAll {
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
        } else {
            Write-Host "Failed to install $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" -ForegroundColor Red
            Log-Message "Failed to install $($update.Name) version $($update.Available). Exit code: $LASTEXITCODE" "error"
        }
    }
}

# Function to download updates offline (Note: winget does not support this directly)
function Run-WingetDownload {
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

Export-ModuleMember -Function Run-WingetUpgrade, Run-WingetUpgradeAll, Run-WingetDownload