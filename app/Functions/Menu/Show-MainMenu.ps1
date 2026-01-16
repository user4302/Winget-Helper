function Show-MainMenu {
    param (
        [string]$Title = 'Winget Upgrade Helper v0.5.3'
    )
    
    Clear-Host
    Write-Host "`n===== $Title =====" -ForegroundColor Cyan
    
    Write-Host "`n=== Updates ===" -ForegroundColor Green
    Write-Host "1. List available updates"
    Write-Host "2. Install specific updates"
    Write-Host "3. Install all updates"
    
    Write-Host "`n=== Download ===" -ForegroundColor Green
    Write-Host "4. Download pending updates"
    Write-Host "5. Search and download package"
    
    Write-Host "`n=== Management ===" -ForegroundColor Green
    Write-Host "6. Export updates to CSV"
    Write-Host "7. Download and install from CSV"
    Write-Host "8. Install offline packages from CSV"
    Write-Host "9. Search and install package"
    
    Write-Host "`n=== System ===" -ForegroundColor Green
    Write-Host "10. Check winget version"
    Write-Host "11. View logs"

    Write-Host "`n0. Exit"
}