function Get-AvailableUpdates {
    [CmdletBinding()]
    param()
    
    
    try {
        Write-Host "`rLoading..." -ForegroundColor Yellow -NoNewline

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
            Write-Host "No updates found." -ForegroundColor Yellow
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
    finally {
        # removed the "Loading..." part when the data loads
        Write-Host "`r" (" " * 20) "`r" -NoNewline
    }
}