function Invoke-InstallFromCsv {
    Write-Host "`n=== Install Updates from CSV ===" -ForegroundColor Yellow
    
    $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
    
    if ([string]::IsNullOrWhiteSpace($inputPath)) {
        Write-Host "No path provided. Operation cancelled." -ForegroundColor Yellow
        return
    }
    
    $csvPath = $null
    if (Test-Path $inputPath -PathType Container) {
        $csvFiles = @(Get-ChildItem -Path $inputPath -Filter "*.csv" -File | Select-Object -ExpandProperty FullName)
        
        if ($csvFiles.Count -eq 0) {
            Write-Host "No CSV files found in directory: $inputPath" -ForegroundColor Red
            return
        }
        
        if ($csvFiles.Count -eq 1) {
            $csvPath = $csvFiles[0]
            Write-Host "Using CSV file: $csvPath" -ForegroundColor Cyan
        }
        else {
            Write-Host "`nMultiple CSV files found. Please select one:" -ForegroundColor Yellow
            for ($i = 0; $i -lt $csvFiles.Count; $i++) {
                Write-Host "$($i + 1). $($csvFiles[$i])" -ForegroundColor Cyan
            }
            
            $selectedIndex = Read-Host "`nEnter the number of the file to use"
            if (-not [int]::TryParse($selectedIndex, [ref]$null) -or 
                [int]$selectedIndex -lt 1 -or 
                [int]$selectedIndex -gt $csvFiles.Count) {
                Write-Host "Invalid selection. Operation cancelled." -ForegroundColor Red
                return
            }
            
            $csvPath = $csvFiles[[int]$selectedIndex - 1]
        }
    }
    else {
        $csvPath = $inputPath
    }
    
    try {
        Write-Host "`nReading packages from CSV file: $csvPath" -ForegroundColor Cyan
        $packages = Import-Csv -Path $csvPath -ErrorAction Stop | ForEach-Object {
            [PSCustomObject]@{
                Name             = $_.Name
                Id               = $_.Id
                Version          = $_.Version
                Available        = $_.Available
                AvailableVersion = $_.Available
                Source           = $_.Source
                Selected         = $true
            }
        }
        
        if ($packages.Count -eq 0) {
            Write-Host "No valid package information found in the CSV file." -ForegroundColor Yellow
            return
        }
        
        Write-Host "`nFound $($packages.Count) packages in the CSV file:" -ForegroundColor Green
        $packages | Format-Table Name, Id, Available -AutoSize
        
        $confirmation = Read-Host "`nDo you want to install these packages? (Y/N)"
        if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
            Write-Host "Installation cancelled by user." -ForegroundColor Yellow
            return
        }
        
        Install-SelectedPackages -Packages $packages
    }
    catch {
        Write-Host "Error processing CSV file: $_" -ForegroundColor Red
        if ($_.Exception -match "does not exist") {
            Write-Host "The specified file or directory does not exist." -ForegroundColor Red
        }
    }
}