# Direct test of winget output parsing

# Simple logging function
function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "[$timestamp] $Message" | Out-File -FilePath ".\test_output.log" -Append
    Write-Host $Message
}

# Clear the log file
"" | Out-File -FilePath ".\test_output.log" -Force

Write-Log "Starting direct test..."

# Path to winget
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Run winget and capture output
Write-Log "Running winget upgrade command..."
try {
    $output = & $wingetPath upgrade --accept-source-agreements --disable-interactivity --include-unknown 2>&1 | Out-String
    $output | Out-File -FilePath ".\winget_raw_output.txt" -Encoding utf8
    Write-Log "Winget command completed. Output saved to winget_raw_output.txt"
    
    # Display first 10 lines of output
    $lines = $output -split "`r?`n"
    Write-Log "First 10 lines of output:"
    for ($i = 0; $i -lt [Math]::Min(10, $lines.Count); $i++) {
        Write-Log "[$i] $($lines[$i])"
    }
    
    # Try to parse the output
    $updates = @()
    $inTable = $false
    $headerSkipped = $false
    
    foreach ($line in $lines) {
        $line = $line.Trim()
        if (-not $line) { continue }
        
        # Check for table header
        if ($line -match '^Name\s+Id\s+Version\s+Available\s+Source$') {
            $inTable = $true
            $headerSkipped = $false
            Write-Log "Found table header"
            continue
        }
        
        # Skip the divider line
        if ($inTable -and $line -match '^-+$') {
            $headerSkipped = $true
            Write-Log "Skipped header divider"
            continue
        }
        
        # Process table rows
        if ($inTable -and $headerSkipped) {
            if ($line.Length -lt 20) { 
                Write-Log "Skipping short line: $line"
                continue 
            }
            
            # Extract fields using fixed positions
            $name = $line.Substring(0, [Math]::Min(40, $line.Length)).Trim()
            $id = ''
            $version = ''
            $available = ''
            $source = 'winget'
            
            if ($line.Length -gt 40) {
                $endIdx = [Math]::Min(70, $line.Length)
                $id = $line.Substring(40, $endIdx - 40).Trim()
            }
            
            if ($line.Length -gt 70) {
                $endIdx = [Math]::Min(85, $line.Length)
                $version = $line.Substring(70, $endIdx - 70).Trim()
            }
            
            if ($line.Length -gt 85) {
                $endIdx = [Math]::Min(100, $line.Length)
                $available = $line.Substring(85, $endIdx - 85).Trim()
            }
            
            if ($line.Length -gt 100) {
                $source = $line.Substring(100).Trim()
            }
            
            # Clean up the name
            $cleanName = $name -replace '\s*\d+(\.\d+)*$', '' -replace '\s*\([^)]+\)$', '' -replace '\s*\[[^]]+\]$', ''
            
            # If name is empty, use part of the ID
            if ([string]::IsWhiteSpace($cleanName)) {
                $idParts = $id.Split('.')
                $cleanName = $idParts[-1] -replace '([a-z])([A-Z])', '$1 $2'
            }
            
            # Clean up version numbers
            $version = $version -replace '[^\d\.]', ''
            $available = $available -replace '[^\d\.]', ''
            
            $update = [PSCustomObject]@{
                Name = $cleanName
                Id = $id
                Version = $version
                Available = $available
                Source = $source
            }
            
            $updates += $update
            Write-Log "Parsed: $($update.Name) ($($update.Id)) $($update.Version) -> $($update.Available)"
        }
    }
    
    # Display results
    Write-Log "`nFound $($updates.Count) updates:"
    $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source | Out-String -Stream | ForEach-Object { Write-Log $_ }
    
    # Save results
    $updates | ConvertTo-Json -Depth 3 | Out-File -FilePath ".\parsed_updates.json" -Encoding utf8
    $updates | Export-Csv -Path ".\parsed_updates.csv" -NoTypeInformation -Encoding UTF8
    Write-Log "Results saved to parsed_updates.json and parsed_updates.csv"
    
} catch {
    Write-Log "Error: $_"
    $_.Exception | Format-List -Force | Out-String | ForEach-Object { Write-Log $_ }
}

Write-Log "Test completed."
