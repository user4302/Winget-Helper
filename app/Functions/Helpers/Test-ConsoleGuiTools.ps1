function Test-ConsoleGuiTools {
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    
    try {
        # Check if PowerShellGet is available
        if (-not (Get-Command -Name Install-Module -ErrorAction SilentlyContinue)) {
            Write-Error "PowerShellGet module is required but not found. It should have been installed during initialization."
            return $false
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
