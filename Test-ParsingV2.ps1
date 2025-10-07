# Test parsing logic with sample winget output
$sampleOutput = @'
Name             ID                Version       Available     Source
-------------------------------------------------------------
7-Zip 23.01 (x64) 7zip.7zip         23.01         25.01        winget
Advanced Renamer  GenioLabs.AdvancedRenamer 4.15      winget        winget
Android Studio    Google.AndroidStudio 2023.2   2025.1.2.12   winget
'@

# Function to parse winget output
function Parse-WingetOutput {
    param (
        [string]$output
    )
    
    $results = @()
    $lines = $output -split "`r?`n" | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    
    foreach ($line in $lines) {
        # Skip header and separator lines
        if ($line -match '^Name\s+ID\s+Version' -or $line -match '^-+$') {
            Write-Host "Skipping: $line" -ForegroundColor Gray
            continue
        }
        
        Write-Host "`nParsing: $line" -ForegroundColor Yellow
        
        # Split the line into tokens
        $tokens = $line -split '\s+'
        $idIndex = -1
        
        # Find the first token that looks like a package ID (contains a dot between letters/numbers)
        for ($i = 0; $i -lt $tokens.Count; $i++) {
            if ($tokens[$i] -match '[a-zA-Z0-9]+\.[a-zA-Z0-9]') {
                # Skip if it looks like a version number (e.g., 1.2.3)
                if ($tokens[$i] -notmatch '^\d+\.\d+(\.\d+)*$') {
                    $idIndex = $i
                    break
                }
            }
        }
        
        if ($idIndex -ge 0) {
            # Everything before the ID is the name
            $name = ($tokens[0..($idIndex-1)] -join ' ').Trim()
            $id = $tokens[$idIndex]
            
            # Remaining parts after the ID
            $remainingParts = $tokens[($idIndex+1)..($tokens.Count-1)]
            
            # Initialize with default values
            $version = 'Unknown'
            $available = 'Unknown'
            $source = 'winget'
            
            # Try to parse version and available version
            if ($remainingParts.Count -ge 2) {
                $version = $remainingParts[0]
                $available = $remainingParts[1]
                
                # If we have more parts, the last one is likely the source
                if ($remainingParts.Count -gt 2) {
                    $source = $remainingParts[-1]
                }
            }
            elseif ($remainingParts.Count -eq 1) {
                $version = $remainingParts[0]
            }
            
            $result = [PSCustomObject]@{
                Name = $name
                ID = $id
                Version = $version
                Available = $available
                Source = $source
                RawLine = $line
                Tokens = $tokens -join '|'
            }
            
            $results += $result
            $result | Format-List | Out-String | Write-Host -ForegroundColor Green
        } else {
            Write-Host "  Could not find a package ID in the line" -ForegroundColor Red
        }
    }
    
    return $results
}

# Test the parsing
$results = Parse-WingetOutput -output $sampleOutput

# Display results
Write-Host "`n=== PARSING RESULTS ===" -ForegroundColor Cyan
$results | Format-Table -AutoSize
