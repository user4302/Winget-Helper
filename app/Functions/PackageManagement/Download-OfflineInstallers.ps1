function Download-OfflineInstallers {
    param (
        [Parameter(Mandatory = $true)]
        [array]$Packages,
        [Parameter(Mandatory = $true)]
        [string]$BaseDownloadDirectory
    )
    
    if ($Packages.Count -eq 0) {
        Write-Host "No packages selected for download." -ForegroundColor Yellow
        return
    }
    
    if (-not (Test-Path -Path $BaseDownloadDirectory)) {
        try {
            New-Item -ItemType Directory -Path $BaseDownloadDirectory -Force | Out-Null
            Write-Host "Created download directory: $BaseDownloadDirectory" -ForegroundColor Green
        }
        catch {
            Write-Host "Failed to create download directory $BaseDownloadDirectory. Error: $_" -ForegroundColor Red
            return
        }
    }
    
    Write-Host "`nThe following packages will be downloaded:" -ForegroundColor Cyan
    
    $table = $Packages | ForEach-Object {
        [PSCustomObject]@{
            'Name'    = if ($_.Name.Length -gt 30) { $_.Name.Substring(0, 27) + '...' } else { $_.Name }
            'ID'      = if ($_.Id.Length -gt 25) { $_.Id.Substring(0, 22) + '...' } else { $_.Id }
            'Current' = $_.Version
            '->'      = '->'
            'New'     = $_.Available
        }
    }
    
    $table | Format-Table -AutoSize -Wrap | Out-String -Width 150 | ForEach-Object {
        $line = $_
        if ($line -match '^\s*Name\s+ID\s+Current\s+-+>\s+New\s*$') {
            Write-Host $line.TrimEnd() -ForegroundColor Cyan
            Write-Host ('-' * $line.TrimEnd().Length) -ForegroundColor DarkGray
        }
        else {
            Write-Host $line.TrimEnd() -ForegroundColor White
        }
    }
    
    $confirmation = Read-Host "`nProceed with download? (Y/N)"
    if ($confirmation -ne 'Y' -and $confirmation -ne 'y') {
        Write-Host "Download cancelled." -ForegroundColor Yellow
        return
    }
    
    foreach ($pkg in $Packages) {
        $pkgId = $pkg.Id
        $pkgName = $pkg.Name
        $pkgVersion = $pkg.Available
        
        $safeDirName = $pkgId -replace '[\/:*?"<>|]', '_'
        $updateDir = Join-Path -Path $BaseDownloadDirectory -ChildPath $safeDirName
        
        if (-not (Test-Path -Path $updateDir)) {
            New-Item -ItemType Directory -Path $updateDir -Force | Out-Null
            Write-Host "Created directory: $updateDir" -ForegroundColor Green
        }
        
        Write-Host "`nDownloading $pkgName ($pkgId) version $pkgVersion..." -ForegroundColor Cyan
        
        try {
            $wingetArgs = @(
                'download',
                '--id', $pkgId,
                '--version', $pkgVersion,
                '--download-directory', $updateDir,
                '--accept-source-agreements',
                '--disable-interactivity'
            )
            
            Write-Host "Running: winget $($wingetArgs -join ' ')" -ForegroundColor Gray
            
            $process = Start-Process -FilePath $script:wingetPath -ArgumentList $wingetArgs -NoNewWindow -PassThru -Wait
            
            if ($process.ExitCode -eq 0) {
                Write-Host "Successfully downloaded $pkgName version $pkgVersion to $updateDir" -ForegroundColor Green
                
                $downloadedFiles = Get-ChildItem -Path $updateDir -File | 
                Where-Object { $_.Extension -in ".exe", ".msix", ".msi", ".appxbundle" }
                
                if ($downloadedFiles.Count -gt 0) {
                    Write-Host "Downloaded files:" -ForegroundColor Green
                    $downloadedFiles | ForEach-Object { Write-Host "  - $($_.Name)" }
                }
                else {
                    Write-Host "Warning: No installer files were found in the download directory." -ForegroundColor Yellow
                }
            }
            else {
                Write-Host "Failed to download $pkgName. Exit code: $($process.ExitCode)" -ForegroundColor Red
            }
        }
        catch {
            Write-Host "Error processing package $($pkg.Name): $_" -ForegroundColor Red
        }
    }
}