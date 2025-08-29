# Simple test to check if winget is working
Write-Host "Testing winget..." -ForegroundColor Cyan

# Try to get winget version
$wingetVersion = winget --version 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "Error running winget: $wingetVersion" -ForegroundColor Red
    exit 1
}

Write-Host "winget version: $wingetVersion" -ForegroundColor Green

# Try to list updates
Write-Host "`nRunning winget upgrade..." -ForegroundColor Cyan
$output = winget upgrade --accept-source-agreements --disable-interactivity --include-unknown

if ($LASTEXITCODE -ne 0) {
    Write-Host "Error running winget upgrade: $output" -ForegroundColor Red
    exit 1
}

Write-Host "`nwinget output:" -ForegroundColor Green
$output | Out-String
