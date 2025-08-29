# Run winget upgrade and capture output
$output = & winget upgrade --accept-source-agreements --disable-interactivity --include-unknown 2>&1

# Display raw output with line numbers and character positions
Write-Host "`n=== RAW OUTPUT ===" -ForegroundColor Cyan
$output | ForEach-Object { 
    "[{0,3}] {1}" -f $output.IndexOf($_), $_
}

# Display character positions for the first few lines
Write-Host "`n=== CHARACTER POSITIONS ===" -ForegroundColor Cyan
$sampleLines = $output | Select-Object -First 10
foreach ($line in $sampleLines) {
    Write-Host "`nLine: '$line'"
    for ($i = 0; $i -lt [Math]::Min(80, $line.Length); $i++) {
        if ($i % 10 -eq 0) {
            Write-Host -NoNewline "`n$i`t"
        }
        Write-Host -NoNewline ("{0,3}" -f $i)
    }
    Write-Host ""
}

# Try to parse the output as a table
Write-Host "`n=== PARSED TABLE ===" -ForegroundColor Cyan
$inTable = $false
$headerProcessed = $false

foreach ($line in $output) {
    $line = $line.Trim()
    
    # Skip empty lines and progress indicators
    if (-not $line -or $line -match '^[\-\\/|\s]+$' -or $line -match '^\d+%$') {
        continue
    }
    
    # Check for table header
    if ($line -match '^Name\s+Id\s+Version\s+Available\s+Source$') {
        $inTable = $true
        $headerProcessed = $false
        Write-Host "`nFound table header:" -ForegroundColor Green
        Write-Host $line -ForegroundColor Green
        continue
    }
    
    # Skip the divider line after header
    if ($inTable -and $line -match '^[\-\s]+$') {
        $headerProcessed = $true
        Write-Host "`nFound table divider:" -ForegroundColor Yellow
        Write-Host $line -ForegroundColor Yellow
        continue
    }
    
    # Process table rows
    if ($inTable -and $headerProcessed) {
        Write-Host "`nParsing row:" -ForegroundColor Cyan
        Write-Host $line -ForegroundColor Cyan
        
        # Try to extract fields using fixed positions
        $name = $line.Substring(0, 40).Trim()
        $id = $line.Substring(40, 40).Trim()
        $version = $line.Substring(80, 20).Trim()
        $available = $line.Substring(100, 20).Trim()
        $source = $line.Substring(120).Trim()
        
        Write-Host "Name: '$name'"
        Write-Host "ID:   '$id'"
        Write-Host "Ver:  '$version'"
        Write-Host "Avail:'$available'"
        Write-Host "Src:  '$source'"
    }
}

Write-Host "`nAnalysis complete. Check the output above to understand the winget output structure." -ForegroundColor Green
