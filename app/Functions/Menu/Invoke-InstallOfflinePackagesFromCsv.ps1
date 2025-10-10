# Import required modules
. "$PSScriptRoot\..\PackageManagement\Install-OfflinePackages.ps1"

function Invoke-InstallOfflinePackagesFromCsv {
    [CmdletBinding()]
    param()
    
    Write-Host "`n=== Install Offline Packages from CSV ===" -ForegroundColor Yellow
    
    $inputPath = Read-Host "Enter path to CSV file or directory containing CSV files"
    
    if ([string]::IsNullOrWhiteSpace($inputPath)) {
        Write-Host "No path provided. Operation cancelled." -ForegroundColor Yellow
        return
    }
    
    # Resolve the input path to handle relative paths
    $resolvedInputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($inputPath)
    
    if (Test-Path $resolvedInputPath -PathType Container) {
        $csvFiles = @(Get-ChildItem -Path $resolvedInputPath -Filter "*.csv" -File | Select-Object -ExpandProperty FullName)
        
        if ($csvFiles.Count -eq 0) {
            Write-Host "No CSV files found in directory: $resolvedInputPath" -ForegroundColor Red
            return
        }
        
        if ($csvFiles.Count -eq 1) {
            $csvPath = $csvFiles[0]
            Write-Host "Using CSV file: $csvPath" -ForegroundColor Cyan
        }
        else {
            Write-Host "`nMultiple CSV files found. Please select one:" -ForegroundColor Yellow
            for ($i = 0; $i -lt $csvFiles.Count; $i++) {
                Write-Host "$($i + 1). $(Split-Path $csvFiles[$i] -Leaf)" -ForegroundColor Cyan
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
        if (-not (Test-Path -Path $resolvedInputPath -PathType Leaf)) {
            Write-Host "CSV file not found: $resolvedInputPath" -ForegroundColor Red
            return
        }
        $csvPath = $resolvedInputPath
    }
    
    # Get the directory containing the CSV file
    $csvDirectory = [System.IO.Path]::GetDirectoryName($csvPath)
    
    # Get all subdirectories that contain installer files
    $installerExtensions = @('.exe', '.msi', '.msix', '.appx', '.msixbundle', '.appxbundle', '.zip')
    $installerDirs = Get-ChildItem -Path $csvDirectory -Directory | Where-Object {
        # Check for installer files in the directory
        $installerFiles = Get-ChildItem -Path $_.FullName -File | 
            Where-Object { $installerExtensions -contains $_.Extension.ToLower() }
            
        $installerFiles.Count -gt 0
    } | Select-Object -ExpandProperty Name
    
    try {
        # Check if ConsoleGuiTools is available
        $guiToolsAvailable = Test-ConsoleGuiTools -ErrorAction SilentlyContinue
        
        Write-Host "`nScanning for installer files in: $csvDirectory" -ForegroundColor Cyan
        
        # Process packages and check for installer availability
        $packages = Import-Csv -Path $csvPath -ErrorAction Stop | ForEach-Object {
            $packageId = $_.Id
            $installerAvailable = $installerDirs -contains $packageId
            
            [PSCustomObject]@{
                Name              = $_.Name
                Id                = $packageId
                Version           = $_.Version
                Source            = $_.Source
                InstallerAvailable = $installerAvailable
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
                Name = 'Package'; 
                Expression = { $_.Name }
            },
            @{
                Name = 'ID';
                Expression = { $_.Id }
            },
            @{
                Name = 'Version'; 
                Expression = { $_.Version }
            },
            @{
                Name = 'Installer';
                Expression = { if ($_.InstallerAvailable) { '✅ Available' } else { '❌ Missing' } }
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
                $status = if ($_.InstallerAvailable) { '✅' } else { '❌' }
                Write-Host "$i. $status $($_.Name) [$($_.Id)] ($($_.Version))" -ForegroundColor Cyan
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
        $selectedPackages | Format-Table Name, Id, Version -AutoSize
        
        $confirm = Read-Host "`nDo you want to install these packages? (Y/N)"
        if ($confirm -ne 'Y' -and $confirm -ne 'y') {
            Write-Host "Installation cancelled by user." -ForegroundColor Yellow
            return
        }
        
        # Create a temporary CSV with selected packages
        $tempCsv = [System.IO.Path]::GetTempFileName()
        $selectedPackages | Export-Csv -Path $tempCsv -NoTypeInformation -Force
        
        try {
            # Get the base directory from the original CSV location
            $csvDirectory = [System.IO.Path]::GetDirectoryName($csvPath)
            
            # Call Install-OfflinePackages with the filtered CSV and skip confirmation
            & (Get-Command Install-OfflinePackages) -CsvPath $tempCsv -BaseDirectory $csvDirectory -SkipConfirmation
        }
        finally {
            # Clean up the temporary file
            if (Test-Path $tempCsv) {
                Remove-Item -Path $tempCsv -Force -ErrorAction SilentlyContinue
            }
        }
    }
    catch {
        Write-Host "An error occurred while processing the CSV file: $_" -ForegroundColor Red
        Write-Host $_.ScriptStackTrace -ForegroundColor DarkGray
    }
}