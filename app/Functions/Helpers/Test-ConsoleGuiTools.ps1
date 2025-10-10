function Test-ConsoleGuiTools {
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    
    try {
        # First, try to import the module
        try {
            Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
            return $true
        }
        catch {
            Write-Verbose "Microsoft.PowerShell.ConsoleGuiTools not found, attempting to install..."
        }

        # If we get here, try to install the module
        Write-Host "Microsoft.PowerShell.ConsoleGuiTools not found. Installing..." -ForegroundColor Yellow
        
        try {
            # Install the module
            Install-Module -Name Microsoft.PowerShell.ConsoleGuiTools -Force -Scope CurrentUser -ErrorAction Stop
            
            # Import the newly installed module
            Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
            Write-Host "Microsoft.PowerShell.ConsoleGuiTools installed successfully." -ForegroundColor Green
            return $true
        }
        catch {
            Write-Host "Failed to install Microsoft.PowerShell.ConsoleGuiTools: $_" -ForegroundColor Red
            Write-Host "Falling back to basic CLI mode. Some features may be limited." -ForegroundColor Yellow
            return $false
        }
    }
    catch {
        Write-Host "Error checking ConsoleGuiTools: $_" -ForegroundColor Red
        return $false
    }
}
