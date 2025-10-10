function Invoke-DownloadUsingCsv {
    Write-Host "`n=== Download Updates Using CSV ===" -ForegroundColor Yellow
    
    $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
    
    if ([string]::IsNullOrWhiteSpace($inputPath)) {
        Write-Host "No path provided. Operation cancelled." -ForegroundColor Yellow
        return
    }
    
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
        # Check if ConsoleGuiTools is available
        $guiToolsAvailable = Test-ConsoleGuiTools
        
        $packages = Import-Csv -Path $csvPath -ErrorAction Stop | ForEach-Object {
            [PSCustomObject]@{
                Name      = $_.Name
                Id        = $_.Id
                Version   = $_.Version
                Available = $_.Available
                Source    = $_.Source
                Selected  = $false
            }
        }
        
        if ($packages.Count -eq 0) {
            Write-Host "No valid package information found in the CSV file." -ForegroundColor Yellow
            return
        }
        
        $selectedPackages = @()
        
        if ($guiToolsAvailable) {
            # Use ConsoleGuiTools for selection with better formatting
            $selected = $packages | Select-Object @{
                Name = "Package"; 
                Expression = { $_.Name }
            },
            @{
                Name = "ID";
                Expression = { $_.Id }
            },
            @{
                Name = "Current"; 
                Expression = { $_.Version }
            },
            @{
                Name = "Available"; 
                Expression = { $_.Available }
            } |
            Out-ConsoleGridView -Title "Select packages to download (Space to select, Enter to confirm)" -OutputMode Multiple
            
            if ($selected -and $selected.Count -gt 0) {
                # Get the selected packages by ID
                $selectedIds = $selected | ForEach-Object { $_.ID }
                $selectedPackages = $packages | Where-Object { $_.Id -in $selectedIds } | ForEach-Object {
                    $_.Selected = $true
                    $_
                }
            }
        } else {
            # Fallback to basic selection
            Write-Host "`nFound $($packages.Count) packages in the CSV file:" -ForegroundColor Green
            $i = 1
            $packages | ForEach-Object {
                Write-Host "$i. $($_.Name) [$($_.Id)] ($($_.Version) -> $($_.Available))" -ForegroundColor Cyan
                $i++
            }
            Write-Host "0. Cancel" -ForegroundColor Yellow

            $selection = Read-Host "`nEnter the numbers of the packages to download (comma-separated) or press Enter to cancel"
            
            if (-not [string]::IsNullOrWhiteSpace($selection)) {
                $indices = $selection -split ',' | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $packages.Count }
                $selectedPackages = $indices | ForEach-Object { 
                    $packages[$_].Selected = $true
                    $packages[$_]
                }
            }
        }
        
        if ($selectedPackages.Count -eq 0) {
            Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
            return
        }
        
        Write-Host "`nSelected $($selectedPackages.Count) packages for download:" -ForegroundColor Green
        $selectedPackages | Format-Table Name, Id, Available -AutoSize
        
        $confirm = Read-Host "`nDo you want to download these packages? (Y/N)"
        if ($confirm -ne 'Y' -and $confirm -ne 'y') {
            Write-Host "Download cancelled by user." -ForegroundColor Yellow
            return
        }
        
        $downloadDir = Get-DownloadDirectory
        if ($downloadDir) {
            Download-OfflineInstallers -Packages $selectedPackages -BaseDownloadDirectory $downloadDir
        }
    } catch {
        Write-Host "An error occurred while processing the CSV file: $_" -ForegroundColor Red
        Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray
    }
}