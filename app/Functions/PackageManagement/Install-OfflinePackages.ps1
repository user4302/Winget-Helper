function Install-OfflinePackages {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$CsvPath
    )

    $resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CsvPath)
    
    if (Test-Path -Path $resolvedPath -PathType Container) {
        $csvFiles = Get-ChildItem -Path $resolvedPath -Filter "*.csv" -File
        if ($csvFiles.Count -eq 0) {
            Write-Host "No CSV files found in directory: $resolvedPath" -ForegroundColor Red
            return $false
        }
        $resolvedPath = $csvFiles[0].FullName
        Write-Host "Using CSV file: $resolvedPath" -ForegroundColor Cyan
    }
    elseif (-not (Test-Path -Path $resolvedPath -PathType Leaf)) {
        Write-Host "CSV file not found: $resolvedPath" -ForegroundColor Red
        return $false
    }
    
    $csvDirectory = [System.IO.Path]::GetDirectoryName($resolvedPath)

    try {
        Write-Host "Reading packages from: $resolvedPath" -ForegroundColor Cyan
        $packages = Import-Csv -Path $resolvedPath -ErrorAction Stop
        
        $requiredColumns = @('Name', 'Id', 'Version')
        $csvColumns = ($packages | Get-Member -MemberType NoteProperty).Name
        
        $missingColumns = $requiredColumns | Where-Object { $_ -notin $csvColumns }
        if ($missingColumns) {
            Write-Host "CSV file is missing required columns: $($missingColumns -join ', ')" -ForegroundColor Red
            Write-Host "Expected CSV format: Name, Id, Version, and other winget export fields" -ForegroundColor Yellow
            return $false
        }
    }
    catch {
        Write-Host "Error reading CSV file: $($_.Exception.Message)" -ForegroundColor Red
        if ($_.Exception -is [System.IO.IOException] -and $_.Exception.Message -like '*used by another process*') {
            Write-Host "The file might be open in another program. Please close it and try again." -ForegroundColor Yellow
        }
        return $false
    }

    if ($packages.Count -eq 0) {
        Write-Host "No packages found in CSV file." -ForegroundColor Yellow
        return $false
    }

    Write-Host "`n=== Offline Package Installation ===" -ForegroundColor Cyan
    Write-Host "Found $($packages.Count) packages in the CSV file." -ForegroundColor White
    
    $packages | Select-Object -First 5 | Format-Table -Property Name, Id, Version -AutoSize
    if ($packages.Count -gt 5) {
        Write-Host "... and $($packages.Count - 5) more packages" -ForegroundColor Gray
    }

    $confirm = Read-Host "`nDo you want to proceed with the installation? (Y/N)"
    if ($confirm -ne 'Y' -and $confirm -ne 'y') {
        Write-Host "Installation cancelled by user." -ForegroundColor Yellow
        return $false
    }

    $successCount = 0
    $failedCount = 0
    $processedPackages = @()

    foreach ($pkg in $packages) {
        $pkgId = $pkg.Id
        $pkgName = $pkg.Name
        $pkgVersion = $pkg.Version
        
        if ($processedPackages -contains $pkgId) {
            Write-Host "`nSkipping duplicate package: $pkgName ($pkgId)" -ForegroundColor Yellow
            continue
        }
        $processedPackages += $pkgId
        
        $pkgDir = Join-Path $csvDirectory $pkgId
        if (-not (Test-Path -Path $pkgDir -PathType Container)) {
            Write-Host "`nSkipping $pkgName - Package directory not found: $pkgDir" -ForegroundColor Yellow
            $failedCount++
            continue
        }
        
        $installerFiles = Get-ChildItem -Path $pkgDir -File | 
        Where-Object { $_.Extension -notin @('.yaml', '.json', '.manifest', '.msix', '.appx', '.msixbundle', '.appxbundle') }
        
        if ($installerFiles.Count -eq 0) {
            Write-Host "`nSkipping $pkgName - No installer files found in: $pkgDir" -ForegroundColor Yellow
            $failedCount++
            continue
        }
        
        $installerPath = $installerFiles[0].FullName
        $installerName = $installerFiles[0].Name
        $extension = [System.IO.Path]::GetExtension($installerPath).ToLower().TrimStart('.')
        
        if ($installerName -match 'nullsoft') {
            $installerType = 'nullsoft'
        }
        elseif ($installerName -match 'inno' -or $installerName -match '^setup_') {
            $installerType = 'inno'
        }
        elseif ($extension -eq 'msi') {
            $installerType = 'msi'
        }
        else {
            $installerType = $extension
        }

        Write-Host "`nInstalling $pkgName ($installerName) [$installerType]..." -ForegroundColor Cyan

        try {
            $process = $null
            $processArgs = @{
                Wait             = $true
                PassThru         = $true
                ErrorAction      = 'Stop'
                WorkingDirectory = $installerFiles[0].DirectoryName
            }
            $success = $false

            $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
            if (-not $isAdmin) {
                $processArgs.Verb = 'runas'
            }

            $installerType = 'exe'
            
            if ($installerName -match 'nullsoft') {
                $installerType = 'nullsoft'
            }
            elseif ($installerName -match 'inno' -or $installerName -match '^setup_') {
                $installerType = 'inno'
            }
            elseif ($extension -eq 'msi') {
                $installerType = 'msi'
            }
            elseif ($extension -in @('msix', 'appx', 'msixbundle', 'appxbundle')) {
                $installerType = 'msix'
            }
            elseif ($extension -eq 'zip') {
                $installerType = 'zip'
            }

            Write-Host "Detected installer type: $installerType" -ForegroundColor Cyan

            switch ($installerType) {
                'msi' {
                    $processArgs.ArgumentList = @("/i", "`"$installerPath`"", "/qn", "/norestart")
                    $processArgs.FilePath = 'msiexec.exe'
                    $process = Start-Process @processArgs
                    $success = ($process.ExitCode -eq 0) -or ($process.ExitCode -eq 3010)
                }
                'nullsoft' {
                    $processArgs.ArgumentList = @("/S")
                    $processArgs.FilePath = $installerPath
                    $process = Start-Process @processArgs
                    $success = $process.ExitCode -eq 0
                }
                'inno' {
                    $processArgs.ArgumentList = @("/VERYSILENT", "/NORESTART")
                    $processArgs.FilePath = $installerPath
                    $process = Start-Process @processArgs
                    $success = $process.ExitCode -eq 0
                }
                'msix' {
                    if (-not $isAdmin) {
                        Write-Host "Admin rights required for installing $extension packages." -ForegroundColor Yellow
                        $failedCount++
                        continue
                    }
                    try {
                        Add-AppxPackage -Path $installerPath -ForceApplicationShutdown -ErrorAction Stop
                        $success = $true
                    }
                    catch {
                        Write-Host "Error installing $installerName : $_" -ForegroundColor Red
                        $success = $false
                    }
                }
                'zip' {
                    try {
                        $extractPath = Join-Path -Path (Split-Path -Path $installerPath -Parent) -ChildPath ([System.IO.Path]::GetFileNameWithoutExtension($installerPath))
                        Expand-Archive -Path $installerPath -DestinationPath $extractPath -Force -ErrorAction Stop
                        Write-Host "Extracted to: $extractPath" -ForegroundColor Green
                        $success = $true
                    }
                    catch {
                        $success = $false
                    }
                }
                default {
                    Write-Host "Unsupported installer type: $extension" -ForegroundColor Yellow
                    $failedCount++
                    continue
                }
            }

            if ($success) {
                Write-Host "Successfully installed $pkgName" -ForegroundColor Green
                $successCount++
            }
            else {
                $exitCode = $process ? $process.ExitCode : "N/A"
                Write-Host "Failed to install $pkgName. Exit code: $exitCode" -ForegroundColor Red
                $failedCount++
            }
        }
        catch {
            Write-Host "Error installing $pkgName`: $_" -ForegroundColor Red
            $failedCount++
        }
    }

    Write-Host "`n=== Installation Summary ===" -ForegroundColor Cyan
    Write-Host "Successfully installed: $successCount" -ForegroundColor Green
    if ($failedCount -gt 0) {
        Write-Host "Failed to install: $failedCount" -ForegroundColor Red
    }
    Write-Host "Total packages processed: $($packages.Count)" -ForegroundColor White
    
    return $failedCount -eq 0
}