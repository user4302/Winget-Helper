function Invoke-InstallOfflinePackagesFromCsv {
    Write-Host "`n=== Install Offline Packages from CSV ===" -ForegroundColor Yellow
    $csvPath = Read-Host "Enter path to CSV file with offline installers"
    if (-not [string]::IsNullOrWhiteSpace($csvPath)) {
        Install-OfflinePackages -CsvPath $csvPath
    }
    else {
        Write-Host "No CSV file path provided." -ForegroundColor Yellow
    }
}