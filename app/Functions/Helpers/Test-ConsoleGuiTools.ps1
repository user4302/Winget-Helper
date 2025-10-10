function Test-ConsoleGuiTools {
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    
    try {
        # First ensure PowerShellGet is available
        if (-not (Get-Command -Name Install-Module -ErrorAction SilentlyContinue)) {
            Write-Host "PowerShellGet is required for GUI features. Attempting to install..." -ForegroundColor Yellow
            
            # Dot-source the Install-PowerShellGet function
            $installScriptPath = Join-Path -Path $PSScriptRoot -ChildPath 'Install-PowerShellGet.ps1'
            if (Test-Path $installScriptPath) {
                . $installScriptPath
                if (-not (Install-PowerShellGet)) {
                    throw "Failed to install PowerShellGet"
                }
            }
            else {
                throw "Install-PowerShellGet.ps1 not found at $installScriptPath"
            }
        }
        
        # Check if ConsoleGuiTools is already installed
        $module = Get-Module -Name Microsoft.PowerShell.ConsoleGuiTools -ListAvailable
        if (-not $module) {
            Write-Host "Microsoft.PowerShell.ConsoleGuiTools module not found. Installing..." -ForegroundColor Yellow
            try {
                # Ensure we're using TLS 1.2 for the download
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                
                # Install the module
                Install-Module -Name Microsoft.PowerShell.ConsoleGuiTools -Force -Scope CurrentUser -SkipPublisherCheck -ErrorAction Stop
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
        
        # Module exists, try to import it
        try {
            Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
            return $true
        }
        catch {
            Write-Host "Failed to import Microsoft.PowerShell.ConsoleGuiTools: $_" -ForegroundColor Red
            Write-Host "Falling back to basic CLI mode. Some features may be limited." -ForegroundColor Yellow
            return $false
        }
    }
    catch {
        Write-Host "Error setting up GUI tools: $_" -ForegroundColor Red
        Write-Host "Falling back to basic CLI mode. Some features may be limited." -ForegroundColor Yellow
        return $false
    }
}
