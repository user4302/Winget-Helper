function Invoke-ImportUpdatesFromCsv {
    Write-Host "`n=== Import Updates from CSV ===" -ForegroundColor Yellow
    $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
    
    if ([string]::IsNullOrWhiteSpace($inputPath)) {
        Write-Host "No path provided. Operation cancelled." -ForegroundColor Yellow
        return
    }
    
    if (Test-Path -Path $inputPath -PathType Container) {
        $csvFiles = Get-ChildItem -Path $inputPath -Filter "*.csv" -File | Select-Object -ExpandProperty FullName
        
        if ($csvFiles.Count -eq 0) {
            Write-Host "No CSV files found in directory: $inputPath" -ForegroundColor Yellow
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
    if (-not (Test-Path -Path $csvPath -PathType Leaf)) {
        Write-Host "CSV file not found: $csvPath" -ForegroundColor Red
        return
    }
    
    try {
        $guiToolsAvailable = Test-ConsoleGuiTools
        $packages = Import-Csv -Path $csvPath -ErrorAction Stop
        
        if ($packages.Count -eq 0) {
            Write-Host "No packages found in the CSV file." -ForegroundColor Yellow
            return
        }
        
        $requiredColumns = @('Id', 'Name', 'Version', 'Available')
        $csvColumns = ($packages | Get-Member -MemberType NoteProperty).Name
        $missingColumns = $requiredColumns | Where-Object { $_ -notin $csvColumns }
        
        if ($missingColumns) {
            Write-Host "CSV file is missing required columns: $($missingColumns -join ', ')" -ForegroundColor Red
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
            Out-ConsoleGridView -Title "Select packages to install (Space to select, Enter to confirm)" -OutputMode Multiple
            
            if ($selected -and $selected.Count -gt 0) {
                # Get the selected packages by ID
                $selectedIds = $selected | ForEach-Object { $_.ID }
                $selectedPackages = $packages | Where-Object { $_.Id -in $selectedIds }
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

            $selection = Read-Host "`nEnter the numbers of the packages to install (comma-separated) or press Enter to cancel"
            
            if (-not [string]::IsNullOrWhiteSpace($selection)) {
                $indices = $selection -split ',' | ForEach-Object { [int]$_ - 1 } | Where-Object { $_ -ge 0 -and $_ -lt $packages.Count }
                $selectedPackages = $indices | ForEach-Object { $packages[$_] }
            }
        }
        
        if ($selectedPackages.Count -eq 0) {
            Write-Host "No packages selected or selection cancelled." -ForegroundColor Yellow
            return
        }
        
        Write-Host "`nSelected $($selectedPackages.Count) packages for installation:" -ForegroundColor Green
        $selectedPackages | Format-Table Name, Id, Available -AutoSize
        
        $confirm = Read-Host "`nDo you want to install these packages? (Y/N)"
        if ($confirm -ne 'Y' -and $confirm -ne 'y') {
            Write-Host "Installation cancelled by user." -ForegroundColor Yellow
            return
        }
        
        $successCount = 0
        $failCount = 0
        
        foreach ($pkg in $selectedPackages) {
            try {
                Write-Host "`nInstalling $($pkg.Name) ($($pkg.Id))..." -ForegroundColor Cyan
                $installArgs = @(
                    "install",
                    "--id", $pkg.Id,
                    "--exact",
                    "--accept-package-agreements",
                    "--accept-source-agreements"
                )
                
                if (-not [string]::IsNullOrWhiteSpace($pkg.Available)) {
                    $installArgs += "--version"
                    $installArgs += $pkg.Available
                }
                
                $process = Start-Process -FilePath "winget" -ArgumentList $installArgs -NoNewWindow -Wait -PassThru
                
                if ($process.ExitCode -eq 0) {
                    Write-Host "Successfully installed $($pkg.Name)" -ForegroundColor Green
                    $successCount++
                } else {
                    Write-Host "Failed to install $($pkg.Name) (Exit code: $($process.ExitCode))" -ForegroundColor Red
                    $failCount++
                }
            }
            catch {
                Write-Host "Error installing $($pkg.Name): $_" -ForegroundColor Red
                $failCount++
            }
        }
        
        Write-Host "`n=== Installation Summary ===" -ForegroundColor Cyan
        Write-Host "Successfully installed: $successCount" -ForegroundColor Green
        if ($failCount -gt 0) {
            Write-Host "Failed to install: $failCount" -ForegroundColor Red
        }
    }
    catch {
        Write-Host "Error processing CSV file: $_" -ForegroundColor Red
        if ($_.Exception -is [System.IO.IOException]) {
            Write-Host "The file might be in use by another process." -ForegroundColor Yellow
        }
    }
}