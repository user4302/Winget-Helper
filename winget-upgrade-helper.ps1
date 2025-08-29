# Winget Upgrade Helper - Simple Version
# Lists available winget upgrades with a basic menu

# Set error action preference
$ErrorActionPreference = 'Stop'

# Winget path
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Check if winget is available
if (-not (Test-Path $wingetPath)) {
    Write-Host "Error: Winget not found at $wingetPath" -ForegroundColor Red
    Write-Host "Please install winget first: https://learn.microsoft.com/en-us/windows/package-manager/winget/"
    exit 1
}

# Clear the screen
Clear-Host

# Show menu
function Show-Menu {
    param (
        [string]$Title = 'Winget Upgrade Helper'
    )
    
    Write-Host "`n===== $Title =====" -ForegroundColor Cyan
    Write-Host "1. List available updates"
    Write-Host "2. Install all updates"
    Write-Host "3. Check winget version"
    Write-Host "Q. Quit"
}

try {
    # Main loop
    do {
        Show-Menu
        $selection = Read-Host "`nPlease make a selection"
        
        switch ($selection) {
            '1' {
                Write-Host "`n=== Checking for updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --disable-interactivity --accept-source-agreements
            }
            '2' {
                Write-Host "`n=== Installing all updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --all --disable-interactivity --accept-source-agreements
            }
            '3' {
                Write-Host "`n=== Winget Version ===" -ForegroundColor Yellow
                & $wingetPath --version
            }
            'q' { break }
            default { 
                Write-Host "Invalid selection, please try again." -ForegroundColor Red 
                continue
            }
        }
        
        if ($selection -ne 'q') {
            Write-Host "`nPress any key to continue..."
            $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
        }
        
    } while ($selection -ne 'q')
    
    Write-Host "`nThank you for using Winget Upgrade Helper!" -ForegroundColor Green
} catch {
    Write-Host "`nAn error occurred: $_" -ForegroundColor Red
    exit 1
}
