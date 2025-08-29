# Quick test for winget output parsing

# Create logs directory if it doesn't exist
$logDir = Join-Path -Path $PSScriptRoot -ChildPath "logs"
if (-not (Test-Path -Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir | Out-Null
}

# Simple logging function
function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logFile = Join-Path -Path $logDir -ChildPath "test_$(Get-Date -Format 'yyyyMMdd').log"
    "[$timestamp] $Message" | Out-File -FilePath $logFile -Append -Encoding UTF8
    Write-Host $Message
}

# Path to winget
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Check if winget exists
if (-not (Test-Path $wingetPath)) {
    Write-Log "Error: winget not found at $wingetPath"
    exit 1
}

Write-Log "Found winget at: $wingetPath"

# Run winget and capture output to a file
$outputFile = Join-Path -Path $PSScriptRoot -ChildPath "winget_output_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
Write-Log "Running winget upgrade command..."

# Run winget with --disable-interactivity to suppress progress bars
$process = Start-Process -FilePath $wingetPath -ArgumentList @("upgrade", "--disable-interactivity", "--accept-source-agreements", "--include-unknown") `
    -NoNewWindow -PassThru -RedirectStandardOutput $outputFile -Wait -ErrorAction Stop

# Check if output file was created
if (-not (Test-Path $outputFile)) {
    Write-Log "Error: Failed to create output file at $outputFile"
    exit 1
}

# Read the output
$output = Get-Content -Path $outputFile -ErrorAction SilentlyContinue

if (-not $output) {
    Write-Log "Error: No output received from winget command"
    exit 1
}

# Display first 20 lines of output
Write-Log "First 20 lines of winget output:"
$output | Select-Object -First 20 | ForEach-Object { Write-Log "  $_" }

# Try to parse the output
$updates = @()
$inTable = $false
$headerSkipped = $false

foreach ($line in $output) {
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
    if ($inTable -and $line -match '^[-]+$') {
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
        if ([string]::IsNullOrWhiteSpace($cleanName)) {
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
if ($updates.Count -gt 0) {
    Write-Log "`nFound $($updates.Count) updates:"
    $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source | Out-String -Stream | ForEach-Object { Write-Log "  $_" }
    
    # Save results
    $updates | ConvertTo-Json -Depth 3 | Out-File -FilePath "$PSScriptRoot\parsed_updates.json" -Encoding utf8
    $updates | Export-Csv -Path "$PSScriptRoot\parsed_updates.csv" -NoTypeInformation -Encoding UTF8
    Write-Log "Results saved to parsed_updates.json and parsed_updates.csv"
} else {
    Write-Log "No updates found in the output"
}

Write-Log "Test completed."
