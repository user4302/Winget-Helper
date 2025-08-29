# Quick test of winget output parsing

# Import the main script
. .\winget_upgrade_helper.ps1

# Run the winget command directly
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
$outputFile = ".\winget_raw_output.txt"

# Run winget and capture output
Write-Host "Running winget upgrade command..." -ForegroundColor Cyan
& $wingetPath upgrade --accept-source-agreements --disable-interactivity --include-unknown | Out-File -FilePath $outputFile -Encoding utf8

# Display the first 20 lines of output
Write-Host "`nFirst 20 lines of winget output:" -ForegroundColor Cyan
Get-Content $outputFile -TotalCount 20 | ForEach-Object { 
    $line = $_
    $lineNumber = [array]::IndexOf((Get-Content $outputFile -TotalCount 20), $line) + 1
    Write-Host "[$lineNumber] $line" 
}

# Try to parse the output
Write-Host "`nParsing output..." -ForegroundColor Cyan
$updates = List-WingetUpdates

# Display results
if ($updates -and $updates.Count -gt 0) {
    Write-Host "`nFound $($updates.Count) updates:" -ForegroundColor Green
    $updates | Format-Table -AutoSize -Property Name, Id, Version, Available, Source -Wrap
} else {
    Write-Host "No updates found or an error occurred." -ForegroundColor Yellow
}
