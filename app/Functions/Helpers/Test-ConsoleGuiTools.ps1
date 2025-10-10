function Test-ConsoleGuiTools {
    [CmdletBinding()]
    param()
    
    $module = Get-Module -Name Microsoft.PowerShell.ConsoleGuiTools -ListAvailable
    if (-not $module) {
        Write-Host "Microsoft.PowerShell.ConsoleGuiTools module not found. Installing..." -ForegroundColor Yellow
        try {
            Install-Module -Name Microsoft.PowerShell.ConsoleGuiTools -Force -Scope CurrentUser -SkipPublisherCheck -ErrorAction Stop
            Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction Stop
            Write-Host "Microsoft.PowerShell.ConsoleGuiTools installed successfully." -ForegroundColor Green
            return $true
        }
        catch {
            Write-Host "Failed to install Microsoft.PowerShell.ConsoleGuiTools: $_" -ForegroundColor Red
            return $false
        }
    }
    else {
        Import-Module Microsoft.PowerShell.ConsoleGuiTools -Force -ErrorAction SilentlyContinue
        return $true
    }
}
