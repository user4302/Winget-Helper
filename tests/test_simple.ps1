# Simple test for winget-upgrade-helper-simple.ps1

# Set error action
$ErrorActionPreference = 'Stop'

try {
    Write-Host "=== Testing winget-upgrade-helper-simple.ps1 ===" -ForegroundColor Cyan
    
    # Check if winget is available
    $wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
    if (-not (Test-Path $wingetPath)) {
        Write-Host "Winget not found at: $wingetPath" -ForegroundColor Red
        Write-Host "Please install winget first: https://learn.microsoft.com/en-us/windows/package-manager/winget/"
        exit 1
    }
    
    Write-Host "✓ Winget found at: $wingetPath" -ForegroundColor Green
    
    # Test listing updates
    Write-Host "`n=== Testing list functionality ===" -ForegroundColor Cyan
    & .\winget-upgrade-helper-simple.ps1 -List
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "✗ List test failed with exit code $LASTEXITCODE" -ForegroundColor Red
        exit $LASTEXITCODE
    }
    
    Write-Host "`n✓ List test completed successfully" -ForegroundColor Green
    
    # Test WhatIf mode
    Write-Host "`n=== Testing WhatIf mode ===" -ForegroundColor Cyan
    & .\winget-upgrade-helper-simple.ps1 -InstallAll -WhatIf
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host "✗ WhatIf test failed with exit code $LASTEXITCODE" -ForegroundColor Red
        exit $LASTEXITCODE
    }
    
    Write-Host "`n✓ WhatIf test completed successfully" -ForegroundColor Green
    
    Write-Host "`n=== All tests passed! ===" -ForegroundColor Green
    
} catch {
    Write-Host "`n=== TEST FAILED ===" -ForegroundColor Red
    Write-Host "Error: $_" -ForegroundColor Red
    Write-Host "Stack Trace: $($_.ScriptStackTrace)" -ForegroundColor DarkGray
    exit 1
}
