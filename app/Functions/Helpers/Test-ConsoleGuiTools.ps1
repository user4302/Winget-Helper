function Test-ConsoleGuiTools {
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    
    # First try to import the module
    try {
        Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
        return $true
    }
    catch {
        Write-Verbose "Microsoft.PowerShell.ConsoleGuiTools not found, attempting to install..."
    }
    
    # If import failed, try to install the module
    try {
        Write-Host "Installing Microsoft.PowerShell.ConsoleGuiTools module..." -ForegroundColor Cyan
        Install-Module -Name Microsoft.PowerShell.ConsoleGuiTools -Force -Scope CurrentUser -ErrorAction Stop
        
        # Try importing again after installation
        Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
        Write-Host "Microsoft.PowerShell.ConsoleGuiTools installed successfully!" -ForegroundColor Green
        return $true
    }
    catch {
        Write-Verbose "Failed to install/import Microsoft.PowerShell.ConsoleGuiTools: $_"
        Write-Host "GUI features not available. Falling back to basic CLI mode. Some features may be limited." -ForegroundColor Yellow
        return $false
    }
}
