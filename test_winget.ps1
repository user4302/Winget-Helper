# Test script to understand winget output format

# Run winget upgrade and capture output
$output = & winget upgrade --accept-source-agreements --disable-interactivity --include-unknown 2>&1

# Display raw output with line numbers
Write-Host "=== RAW OUTPUT ===" -ForegroundColor Cyan
$output | ForEach-Object { 
    $line = $_
    $lineNumber = [array]::IndexOf($output, $line) + 1
    Write-Host "`n[Line $lineNumber]" -ForegroundColor Yellow
    Write-Host "Content: '$line'"
    
    # Display character positions
    Write-Host "Positions: 0" -NoNewline
    for ($i = 1; $i -lt [Math]::Min(100, $line.Length); $i++) {
        if ($i % 10 -eq 0) {
            Write-Host -NoNewline " "
        }
        Write-Host -NoNewline ($i % 10)
    }
    Write-Host ""
    
    # Display the line with visible whitespace
    $visibleLine = $line -replace ' ', '·' -replace '\t', '→' -replace '\r', '⏎' -replace '\n', '↵'
    Write-Host "Visible:   $visibleLine"
}

# Try to parse as table
Write-Host "`n=== PARSED TABLE ===" -ForegroundColor Green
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
        Write-Host "`nFound table header: $line" -ForegroundColor Green
        continue
    }
    
    # Skip the divider line after header
    if ($inTable -and $line -match '^[\-\s]+$') {
        $headerProcessed = $true
        Write-Host "Found table divider" -ForegroundColor Yellow
        continue
    }
    
    # Process table rows
    if ($inTable -and $headerProcessed) {
        Write-Host "`nParsing row: $line" -ForegroundColor Cyan
        
        # Try to split on multiple spaces
        $fields = $line -split '\s{2,}'
        Write-Host "Fields: $($fields.Count)" -ForegroundColor Magenta
        
        for ($i = 0; $i -lt $fields.Count; $i++) {
            Write-Host "  [$i] '$($fields[$i])'"
        }
    }
}

Write-Host "`nTest complete. Check the output above to understand the winget output structure." -ForegroundColor Green
