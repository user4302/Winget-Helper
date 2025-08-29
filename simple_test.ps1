# Simple test to capture winget output
$output = & winget upgrade --accept-source-agreements --disable-interactivity --include-unknown 2>&1

# Save raw output to file
$output | Out-File -FilePath ".\winget_raw_output.txt" -Encoding utf8

# Display first 20 lines
Write-Host "=== First 20 lines of winget output ===" -ForegroundColor Cyan
$output | Select-Object -First 20 | ForEach-Object { 
    "[$_]" 
}
