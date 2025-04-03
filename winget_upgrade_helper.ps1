Import-Module -Name "$PSScriptRoot\Functions\FunctionsSerialization.psm1" -Function Export-UpdateList, Import-UpdateList
Import-Module -Name "$PSScriptRoot\Functions\FunctionsWinget.psm1" -Function Use-WingetUpgrade, Use-WingetUpgradeAll, Use-WingetDownload
Import-Module -Name "$PSScriptRoot\Functions\FunctionsUtilities.psm1" -Function Write-Log, Get-DownloadsFolderPath
Import-Module -Name "$PSScriptRoot\Functions\FunctionsOfflineInstaller.psm1" -Function Install-OfflineInstallers, Install-Dependencies, Resolve-Applications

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
    Write-Log "User initial choice: $initialChoice" "input"
    if ($initialChoice -eq '0') {
        Write-Host "Exiting."
        Write-Log "Exiting." "output"
        break
    } elseif ($initialChoice -eq '2') {
        $directoryPath = Read-Host "Enter the directory path containing .wuh files"
        Write-Log "User entered directory path: $directoryPath" "input"
        Import-UpdateList -DirectoryPath $directoryPath
        Read-Host "Press Enter to return to the main menu..."
        continue
    } elseif ($initialChoice -eq '3') {
        $baseDirectory = Read-Host "Enter the base directory path for offline updates"
        Write-Log "User entered base directory path: $baseDirectory" "input"
        Install-OfflineInstallers -BaseDirectory $baseDirectory
        Read-Host "Press Enter to return to the main menu..."
        continue
    } elseif ($initialChoice -ne '1') {
        Write-Host "Invalid choice. Returning to main menu."
        Write-Log "Invalid choice. Returning to main menu." "error"
        continue
    }

    $updates = Use-WingetUpgrade
    if ($updates.Count -eq 0) {
        Write-Host "No updates available." -ForegroundColor Green
        Write-Log "No updates available." "output"
        Read-Host "Press Enter to return to the main menu..."
        continue
    }

    Write-Host "Available updates:"
    Write-Log "Available updates:" "output"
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
    Write-Log "User choice: $choice" "input"
    $defaultDownloadDir = Join-Path -Path (Get-DownloadsFolderPath) -ChildPath "Winget"
    if ($choice -eq '1') {
        Use-WingetUpgradeAll -UpgradesList $updates
    } elseif ($choice -eq '2') {
        $downloadDir = Read-Host "Enter base download directory (default: $defaultDownloadDir)"
        Write-Log "User entered download directory: $downloadDir" "input"
        if ([string]::IsNullOrWhiteSpace($downloadDir)) {
            $downloadDir = $defaultDownloadDir
        }
        Use-WingetDownload -BaseDownloadDirectory $downloadDir -UpgradesList $updates
    } elseif ($choice -eq '3') {
        $exportDir = Read-Host "Enter the directory path to export updates (default: $defaultDownloadDir)"
        Write-Log "User entered export directory: $exportDir" "input"
        if ([string]::IsNullOrWhiteSpace($exportDir)) {
            $exportDir = $defaultDownloadDir
        }
        Export-UpdateList -DirectoryPath $exportDir -AvailableUpgrades $updates
    } elseif ($choice -eq '0') {
        Write-Host "Returning to main menu."
        Write-Log "Returning to main menu." "output"
        continue
    } else {
        Write-Host "Invalid choice. Returning to main menu."
        Write-Log "Invalid choice. Returning to main menu." "error"
    }

    # Pause before returning to the main menu
    Read-Host "Press Enter to return to the main menu..."
}