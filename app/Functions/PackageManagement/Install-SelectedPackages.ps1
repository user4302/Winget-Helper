function Install-SelectedPackages {
    param(
        [Parameter(Mandatory = $true)]
        [array]$Packages
    )
    
    if ($Packages.Count -eq 0) {
        Write-Host "No packages selected for installation." -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nThe following packages will be installed/upgraded:" -ForegroundColor Cyan
    foreach ($pkg in $Packages) {
        Write-Host "- $($pkg.Name) [$($pkg.Source)] $($pkg.AvailableVersion)" -ForegroundColor White
    }
    
    $confirmation = Read-Host "`nProceed with installation? (Y/N)"
    if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
        Write-Host "Installation cancelled." -ForegroundColor Yellow
        return
    }
    
    $successCount = 0
    $failCount = 0
    
    foreach ($pkg in $Packages) {
        $packageId = $pkg.ID
        $packageVersion = $pkg.AvailableVersion
        $packageName = $pkg.Name
        
        Write-Host "`nInstalling $packageName (v$packageVersion)..." -ForegroundColor Cyan
        
        try {
            $installArgs = @(
                "install",
                "--id", $packageId,
                "--exact",
                "--accept-package-agreements",
                "--accept-source-agreements"
            )
            
            if ($packageVersion) {
                $installArgs += "--version", $packageVersion
            }
            
            Write-Host "Running: winget $($installArgs -join ' ')" -ForegroundColor DarkGray
            
            $process = Start-Process -FilePath "winget" -ArgumentList $installArgs -NoNewWindow -PassThru -Wait
            
            if ($process.ExitCode -eq 0) {
                Write-Host "Successfully installed $packageName" -ForegroundColor Green
                $successCount++
            }
            else {
                Write-Host "Failed to install $packageName (Exit code: $($process.ExitCode))" -ForegroundColor Red
                $failCount++
            }
        }
        catch {
            Write-Host "Error installing $packageName : $_" -ForegroundColor Red
            $failCount++
        }
    }
    
    Write-Host "`nInstallation Summary:" -ForegroundColor Cyan
    Write-Host "- Successfully installed: $successCount" -ForegroundColor Green
    if ($failCount -gt 0) {
        Write-Host "- Failed to install: $failCount" -ForegroundColor Red
    }
}