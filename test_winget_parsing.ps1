# Test script for winget output parsing

# Import the main script
. .\winget_upgrade_helper.ps1

# Enable debug logging
$script:DebugPreference = "Continue"
$ErrorActionPreference = "Stop"

# Create a test function to parse winget output
function Test-WingetParsing {
    try {
        Write-Host "Testing winget output parsing..." -ForegroundColor Cyan
        
        # Call the function
        $updates = List-WingetUpdates -Verbose
        
        # Display results
        if ($updates -and $updates.Count -gt 0) {
            Write-Host "`nFound $($updates.Count) updates:" -ForegroundColor Green
            $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source -Wrap
            
            # Save to file for inspection
            $updates | ConvertTo-Json -Depth 3 | Out-File -FilePath ".\test_parsed_updates.json" -Encoding utf8
            Write-Host "`nParsed updates saved to test_parsed_updates.json" -ForegroundColor Cyan
            
            # Save as CSV for better readability
            $updates | Export-Csv -Path ".\test_parsed_updates.csv" -NoTypeInformation -Encoding UTF8
            Write-Host "Parsed updates also saved to test_parsed_updates.csv" -ForegroundColor Cyan
        } else {
            Write-Host "No updates found or an error occurred." -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "Error: $_" -ForegroundColor Red
        $_.Exception | Format-List -Force | Out-String | Write-Host -ForegroundColor Red
    }
}

# Run the test
Test-WingetParsing
