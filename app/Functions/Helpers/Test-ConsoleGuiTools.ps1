function Test-ConsoleGuiTools {
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    
    # Check if module is already imported
    $module = Get-Module -Name Microsoft.PowerShell.ConsoleGuiTools -ErrorAction SilentlyContinue
    if ($null -ne $module) {
        return $true
    }

    try {
        # Try to import the module
        Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
        return $true
    }
    catch {
        Write-Verbose "Microsoft.PowerShell.ConsoleGuiTools not found in session, checking installation..."
    }

    # Check if module is installed but not imported
    $installed = Get-Module -ListAvailable -Name Microsoft.PowerShell.ConsoleGuiTools -ErrorAction SilentlyContinue
    if ($null -ne $installed) {
        try {
            Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
            return $true
        }
        catch {
            Write-Verbose "Found but failed to import Microsoft.PowerShell.ConsoleGuiTools: $_"
        }
    }

    # If we get here, the module needs to be installed
    Write-Host "Microsoft.PowerShell.ConsoleGuiTools not found. Attempting to install..." -ForegroundColor Yellow
    
    try {
        # Try to install with -Force to accept all prompts
        $installParams = @{
            Name = 'Microsoft.PowerShell.ConsoleGuiTools'
            Force = $true
            Scope = 'CurrentUser'
            ErrorAction = 'Stop'
        }
        
        # Try to install using the full command path
        $psExe = (Get-Process -Id $PID).Path
        & $psExe -NoProfile -Command "& {Install-Module @installParams}"
        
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
