# Debug script for winget output parsing

# Import the main script
. .\winget_upgrade_helper.ps1

# Simple logging function
function Write-DebugLog {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logMessage = "[$timestamp] [$Level] $Message"
    Write-Host $logMessage -ForegroundColor Cyan
    $logMessage | Out-File -FilePath ".\debug.log" -Append -Encoding utf8
}

# Test the winget command directly
Write-DebugLog "Testing winget command directly..."
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
$tempFile = [System.IO.Path]::GetTempFileName()

Write-DebugLog "Running: $wingetPath upgrade --accept-source-agreements --disable-interactivity --include-unknown"
Start-Process -FilePath $wingetPath -ArgumentList @("upgrade", "--accept-source-agreements", "--disable-interactivity", "--include-unknown") `
    -NoNewWindow -Wait -RedirectStandardOutput $tempFile

# Read the output
$output = Get-Content -Path $tempFile -Raw -Encoding UTF8
Remove-Item -Path $tempFile -Force -ErrorAction SilentlyContinue

# Save the raw output
$output | Out-File -FilePath ".\winget_raw_debug.txt" -Encoding utf8 -Force
Write-DebugLog "Raw output saved to winget_raw_debug.txt"

# Display first 20 lines
$lines = $output -split "`r?`n"
Write-DebugLog "First 20 lines of output:"
for ($i = 0; $i -lt [Math]::Min(20, $lines.Count); $i++) {
    Write-DebugLog "[$i] $($lines[$i])"
}

# Try to parse the output
Write-DebugLog "`nAttempting to parse the output..."
$updates = @()
$inTable = $false
$headerSkipped = $false

foreach ($line in $lines) {
    $line = $line.Trim()
    
    # Skip empty lines and progress indicators
    if (-not $line -or $line -match '^[\-\\/|\s]+$' -or $line -match '^\d+%$') {
        Write-DebugLog "Skipping line: '$line'" "DEBUG"
        continue
    }
    
    # Check for table header
    if ($line -match '^Name\s+Id\s+Version\s+Available\s+Source$') {
        $inTable = $true
        $headerSkipped = $false
        Write-DebugLog "Found table header"
        continue
    }
    
    # Skip the divider line after header
    if ($inTable -and $line -match '^[-]+$') {
        $headerSkipped = $true
        Write-DebugLog "Skipped header divider"
        continue
    }
    
    # Process table rows
    if ($inTable -and $headerSkipped) {
        # Skip if line is too short to contain package info
        if ($line.Length -lt 20) {
            Write-DebugLog "Line too short, skipping: '$line'" "DEBUG"
            continue
        }
        
        # Extract fields using fixed-width parsing
        $name = $line.Substring(0, [Math]::Min(40, $line.Length)).Trim()
        $id = ''
        $version = ''
        $available = ''
        $source = 'winget'
        
        if ($line.Length -gt 40) {
            $id = $line.Substring(40, [Math]::Min(30, $line.Length - 40)).Trim()
        }
        if ($line.Length -gt 70) {
            $version = $line.Substring(70, [Math]::Min(15, $line.Length - 70)).Trim()
        }
        if ($line.Length -gt 85) {
            $available = $line.Substring(85, [Math]::Min(15, $line.Length - 85)).Trim()
        }
        if ($line.Length -gt 100) {
            $source = $line.Substring(100).Trim()
        }
        
        # Clean up the data
        $version = $version -replace '[^\d\.]', ''
        $available = $available -replace '[^\d\.]', ''
        $cleanName = $name -replace '\s*\d+(\.\d+)*$', '' -replace '\s*\([^)]+\)$', '' -replace '\s*\[[^]]+\]$', ''
        
        Write-DebugLog "Parsed update: $cleanName ($id) $version -> $available"
        
        $updates += [PSCustomObject]@{
            Name = $cleanName
            Id = $id
            Version = $version
            Available = $available
            Source = $source
        }
    }
}

# Display results
Write-DebugLog "`nFound $($updates.Count) updates:"
$updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source

# Save results
$updates | ConvertTo-Json -Depth 3 | Out-File -FilePath ".\parsed_updates.json" -Encoding utf8
Write-DebugLog "Parsed updates saved to parsed_updates.json"
