# Test script for Winget Upgrade Helper parameters

# Import the main script
. .\winget-upgrade-helper.ps1

# Test 1: List updates
Write-Host "`n=== TEST 1: List updates ===" -ForegroundColor Cyan
.\winget-upgrade-helper.ps1 -List -Verbose

# Test 2: List updates from winget source only
Write-Host "`n=== TEST 2: List winget updates ===" -ForegroundColor Cyan
.\winget-upgrade-helper.ps1 -Source Winget -Verbose

# Test 3: WhatIf mode
Write-Host "`n=== TEST 3: WhatIf mode ===" -ForegroundColor Cyan
.\winget-upgrade-helper.ps1 -InstallAll -WhatIf -Verbose

# Test 4: Install specific updates (simulated)
Write-Host "`n=== TEST 4: Install specific updates ===" -ForegroundColor Cyan
.\winget-upgrade-helper.ps1 -Install "*Visual Studio*", "*Git*" -Verbose

# Test 5: Force mode (simulated)
Write-Host "`n=== TEST 5: Force mode ===" -ForegroundColor Cyan
.\winget-upgrade-helper.ps1 -InstallAll -Force -Verbose

Write-Host "`nParameter tests completed!" -ForegroundColor Green
