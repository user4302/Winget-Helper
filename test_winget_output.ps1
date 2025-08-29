# Run winget and capture output
$output = & winget upgrade --accept-source-agreements --disable-interactivity --include-unknown 2>&1

# Display raw output with line numbers and character positions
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

Write-Host "`n=== Testing JSON Output ===" -ForegroundColor Cyan
$jsonOutput = & $wingetPath upgrade --accept-source-agreements --disable-interactivity --include-unknown --output json 2>&1

if ($LASTEXITCODE -eq 0) {
    Write-Host "JSON output received successfully" -ForegroundColor Green
    try {
        $json = $jsonOutput -join "`n" | ConvertFrom-Json -ErrorAction Stop
        Write-Host "Successfully parsed JSON output" -ForegroundColor Green
        Write-Host "Found $($json.updates.Count) updates" -ForegroundColor Green
        
        # Display first update as sample
        if ($json.updates.Count -gt 0) {
            Write-Host "`nSample update:" -ForegroundColor Cyan
            $json.updates[0] | Format-List *
        }
    } catch {
        Write-Host "Failed to parse JSON output: $_" -ForegroundColor Red
    }
} else {
    Write-Host "JSON output not supported or failed" -ForegroundColor Yellow
    Write-Host "Output: $($jsonOutput -join "`n")" -ForegroundColor Yellow
}

# Test text output
Write-Host "`n=== Testing Text Output ===" -ForegroundColor Cyan
$textOutput = & $wingetPath upgrade --accept-source-agreements --disable-interactivity --include-unknown 2>&1

if ($LASTEXITCODE -eq 0) {
    Write-Host "Text output received successfully" -ForegroundColor Green
    Write-Host "First 10 lines of output:" -ForegroundColor Cyan
    $textOutput | Select-Object -First 10 | ForEach-Object { "[$_]" }
    
    # Try to parse the text output
    $headerLine = $textOutput | Where-Object { $_ -match '^Name\s+Id\s+Version' } | Select-Object -First 1
    if ($headerLine) {
        Write-Host "`nFound header line: $headerLine" -ForegroundColor Green
        
        # Find the divider line
        $dividerLine = $textOutput | Where-Object { $_ -match '^[-\s]+$' } | Select-Object -First 1
        if ($dividerLine) {
            Write-Host "Found divider line: $dividerLine" -ForegroundColor Green
            
            # Display first data line
            $dataLine = $textOutput | Where-Object { $_ -match '^\S' -and $_ -notmatch '^Name\s+Id' -and $_ -notmatch '^[-\s]+$' } | Select-Object -First 1
            if ($dataLine) {
                Write-Host "`nSample data line: $dataLine" -ForegroundColor Cyan
                
                # Try to split the line into fields
                $fields = $dataLine -split '\s{2,}'
                Write-Host "`nSplit into $($fields.Count) fields:" -ForegroundColor Cyan
                for ($i = 0; $i -lt $fields.Count; $i++) {
                    Write-Host "[$i] '$($fields[$i])'"
                }
            }
        }
    }
} else {
    Write-Host "Failed to get text output" -ForegroundColor Red
    Write-Host "Error: $($textOutput -join "`n")" -ForegroundColor Red
}

Write-Host "`nTest complete. Check the output above to understand the winget output structure." -ForegroundColor Green
