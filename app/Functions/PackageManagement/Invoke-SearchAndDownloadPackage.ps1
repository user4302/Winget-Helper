function Invoke-SearchAndDownloadPackage {
    $searchTerm = Read-Host "`nEnter package name or part of name to search"
    
    if ([string]::IsNullOrWhiteSpace($searchTerm)) {
        Write-Host "Search term cannot be empty." -ForegroundColor Red
        return
    }
    
    Write-Host "`nSearching for '$searchTerm'..." -ForegroundColor Cyan
    
    try {
        $useJson = $true
        try {
            $searchOutput = & $script:wingetPath search $searchTerm --accept-source-agreements --output json 2>$null
            if (-not $searchOutput -or $searchOutput[0] -ne '[') {
                throw "JSON output not available"
            }
            
            $packages = $searchOutput | ConvertFrom-Json | ForEach-Object {
                [PSCustomObject]@{
                    Name    = $_.Name
                    Id      = $_.Id
                    Version = $_.Version
                    Source  = $_.Source
                }
            }
        }
        catch {
            $useJson = $false
            $searchOutput = & $script:wingetPath search $searchTerm --accept-source-agreements 2>&1 | Out-String
            
            $packages = @()
            $lines = $searchOutput -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
            
            for ($i = 3; $i -lt $lines.Count; $i++) {
                $line = $lines[$i].Trim()
                
                if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^-+$') {
                    continue
                }
                
                if ($line -match '^([^\s]+(?:\s+[^\s]+)*?)\s+([^\s]+(?:\.[^\s]+)*)\s+([^\s]+)\s+([^\s]+)') {
                    $packages += [PSCustomObject]@{
                        Name    = $matches[1].Trim()
                        Id      = $matches[2].Trim()
                        Version = $matches[3].Trim()
                        Source  = $matches[4].Trim()
                    }
                }
            }
        }
        
        if ($packages.Count -eq 0) {
            Write-Host "No packages found matching '$searchTerm'" -ForegroundColor Yellow
            return
        }
        
        $packageObjects = @()
        foreach ($pkg in $packages) {
            $packageObjects += [PSCustomObject]@{
                Name      = $pkg.Name
                Id        = $pkg.Id
                Version   = "Unknown"
                Available = $pkg.Version
                Source    = $pkg.Source
                Selected  = $false
            }
        }
        
        Write-Host "`nSearch Results for '$searchTerm':" -ForegroundColor Green
        $selectedPackages = $packageObjects | Out-GridView -Title "Select packages to download" -PassThru
        
        if ($selectedPackages -and $selectedPackages.Count -gt 0) {
            $downloadDir = Get-DownloadDirectory
            if ($downloadDir) {
                $formattedPackages = $selectedPackages | ForEach-Object {
                    [PSCustomObject]@{
                        Id        = $_.Id.Trim()
                        Name      = $_.Name.Trim()
                        Version   = $_.Version.Trim()
                        Available = $_.Available.Trim()
                        Source    = $_.Source.Trim()
                        Selected  = $false
                    }
                }
                
                Download-OfflineInstallers -Packages $formattedPackages -BaseDownloadDirectory $downloadDir
            }
        }
        else {
            Write-Host "Download cancelled." -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "Error searching for packages: $_" -ForegroundColor Red
        if ($searchOutput) {
            Write-Host "Command output was: $searchOutput" -ForegroundColor Yellow
        }
    }
}