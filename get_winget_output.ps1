# Simple script to capture and display winget output
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
$outputFile = ".\winget_output.txt"

# Delete the output file if it exists
if (Test-Path $outputFile) {
    Remove-Item $outputFile -Force
}

# Run winget and capture output using Start-Process
$process = Start-Process -FilePath $wingetPath `
    -ArgumentList "upgrade --accept-source-agreements --disable-interactivity --include-unknown" `
    -NoNewWindow `
    -RedirectStandardOutput $outputFile `
    -PassThru

# Wait for the process to complete
$process.WaitForExit()

# Check if the output file was created
if (Test-Path $outputFile) {
    # Display the output with line numbers
    $output = Get-Content $outputFile
    Write-Host "=== Winget Output (${outputFile}) ===" -ForegroundColor Cyan
    for ($i = 0; $i -lt $output.Count; $i++) {
        Write-Host "[$i] $($output[$i])" -ForegroundColor Green
    }
} else {
    Write-Host "Error: Failed to capture winget output" -ForegroundColor Red
}
