function Get-AvailableUpdates {
    [CmdletBinding()]
    param()
    
    Write-Host "`n=== Loading available updates... Please wait... ===" -ForegroundColor Yellow
    
    try {
        Write-Host "Using direct winget command..." -ForegroundColor Cyan
        
        try {
            $output = & $script:wingetPath upgrade --include-unknown --accept-source-agreements --output json 2>$null
            
            if ($output -and $output[0] -eq '[') {
                $updatesJson = $output | ConvertFrom-Json
                $updates = @()
                
                foreach ($pkg in $updatesJson) {
                    $updates += [PSCustomObject]@{
                        Name      = $pkg.Name
                        Id        = $pkg.Id
                        Version   = $pkg.InstalledVersion
                        Available = $pkg.AvailableVersion
                        Source    = $pkg.Source
                        Selected  = $false
                    }
                }
                
                if ($updates.Count -gt 0) {
                    Write-Host "Found $($updates.Count) available updates using JSON output." -ForegroundColor Green
                    return $updates
                }
            }
        }
        catch {
            Write-Debug "JSON output not available, falling back to text parsing"
        }
        
        Write-Host "Running: winget upgrade --include-unknown --accept-source-agreements" -ForegroundColor Gray
        $output = & $script:wingetPath upgrade --include-unknown --accept-source-agreements 2>&1 | Out-String
        
        $updates = @()
        $startParsing = $false
        
        foreach ($line in ($output -split "`r?`n")) {
            $trimmed = $line.Trim()
            
            if (-not $trimmed -or $trimmed -match '^-+$') {
                continue
            }
            
            if ($trimmed -match 'Name\s+Id\s+Version\s+Available\s+Source') {
                $startParsing = $true
                continue
            }
            
            if ($startParsing) {
                $parts = $trimmed -split '\s{2,}'
                
                if ($parts.Count -ge 5) {
                    $name = $parts[0..($parts.Count - 5)] -join ' '
                    $id = $parts[$parts.Count - 4]
                    $version = $parts[$parts.Count - 3]
                    $available = $parts[$parts.Count - 2]
                    $source = $parts[$parts.Count - 1]
                    
                    $updates += [PSCustomObject]@{
                        Name      = $name.Trim()
                        Id        = $id.Trim()
                        Version   = $version.Trim()
                        Available = $available.Trim()
                        Source    = $source.Trim()
                        Selected  = $false
                    }
                }
            }
        }
        
        if ($updates.Count -eq 0) {
            Write-Host "No updates found with standard command, trying alternative method..." -ForegroundColor Yellow
            $output = & $script:wingetPath list --upgrade-available --include-unknown --accept-source-agreements 2>&1 | Out-String
            
            $startParsing = $false
            
            foreach ($line in ($output -split "`r?`n")) {
                $trimmed = $line.Trim()
                
                if (-not $trimmed -or $trimmed -match '^-+$') {
                    continue
                }
                
                if ($trimmed -match 'Name\s+Id\s+Version\s+Available\s+Source') {
                    $startParsing = $true
                    continue
                }
                
                if ($startParsing) {
                    $parts = $trimmed -split '\s{2,}'
                    
                    if ($parts.Count -ge 5) {
                        $name = $parts[0..($parts.Count - 5)] -join ' '
                        $id = $parts[$parts.Count - 4]
                        $version = $parts[$parts.Count - 3]
                        $available = $parts[$parts.Count - 2]
                        $source = $parts[$parts.Count - 1]
                        
                        $updates += [PSCustomObject]@{
                            Name      = $name.Trim()
                            Id        = $id.Trim()
                            Version   = $version.Trim()
                            Available = $available.Trim()
                            Source    = $source.Trim()
                            Selected  = $false
                        }
                    }
                }
            }
        }
        
        if ($updates.Count -eq 0) {
            Write-Host "No updates found. Checking for installed packages..." -ForegroundColor Yellow
            $installed = & $script:wingetPath list --accept-source-agreements 2>&1 | Out-String
            
            if (-not [string]::IsNullOrWhiteSpace($installed) -and $installed -notmatch 'No installed package found') {
                Write-Host "Found installed packages but no updates available." -ForegroundColor Green
            }
            else {
                Write-Host "No installed packages found." -ForegroundColor Yellow
            }
        }
        
        return $updates
    }
    catch {
        Write-Host "Error retrieving updates: $_" -ForegroundColor Red
        if ($output) {
            Write-Host "Command output was: $output" -ForegroundColor Yellow
        }
        return @()
    }
}