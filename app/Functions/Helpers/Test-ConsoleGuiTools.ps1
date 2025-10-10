function Test-ConsoleGuiTools {
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    
    try {
        # First ensure PowerShellGet is available and working
        try {
            $null = Get-Command -Name Install-Module -ErrorAction Stop
        }
        catch {
            Write-Host "PowerShellGet is required for GUI features. Attempting to install..." -ForegroundColor Yellow
            
            # Dot-source the Install-PowerShellGet function
            $installScriptPath = Join-Path -Path $PSScriptRoot -ChildPath 'Install-PowerShellGet.ps1'
            if (Test-Path $installScriptPath) {
                . $installScriptPath
                if (-not (Install-PowerShellGet)) {
                    throw "Failed to install PowerShellGet"
                }
                # Force import after installation
                Import-Module PowerShellGet -Force -ErrorAction Stop
            }
            else {
                throw "Install-PowerShellGet.ps1 not found at $installScriptPath"
            }
        }
        
        # Check if ConsoleGuiTools is already installed and can be imported
        try {
            Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
            return $true
        }
        catch {
            Write-Verbose "Microsoft.PowerShell.ConsoleGuiTools not found or failed to import: $_"
        }
        
        # If we get here, we need to install the module
        Write-Host "Microsoft.PowerShell.ConsoleGuiTools module not found. Installing..." -ForegroundColor Yellow
        try {
            # Ensure we're using TLS 1.2 for the download
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            
            # Install the module with retry logic
            $maxRetries = 2
            $retryCount = 0
            $installed = $false
            
            while (-not $installed -and $retryCount -lt $maxRetries) {
                try {
                    if ($retryCount -gt 0) {
                        Write-Host "Retry $retryCount of $maxRetries..." -ForegroundColor Yellow
                    }
                    
                    # Try to uninstall any broken installations first
                    $null = Uninstall-Module -Name Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction SilentlyContinue
                    
                    # Install the module
                    $null = Install-Module -Name Microsoft.PowerShell.ConsoleGuiTools `
                        -Force `
                        -Scope CurrentUser `
                        -SkipPublisherCheck `
                        -AcceptLicense `
                        -ErrorAction Stop
                    
                    $installed = $true
                }
                catch {
                    $retryCount++
                    if ($retryCount -ge $maxRetries) {
                        throw $_
                    }
                    Start-Sleep -Seconds 2
                }
            }
            
            # Final import attempt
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
