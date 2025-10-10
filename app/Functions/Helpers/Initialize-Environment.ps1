function Initialize-Environment {
    [CmdletBinding()]
    param()

    # Set TLS 1.2 for secure downloads
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    # Check and install NuGet provider if needed
    if (-not (Get-PackageProvider -Name NuGet -ErrorAction SilentlyContinue)) {
        Write-Host "Installing NuGet package provider..." -ForegroundColor Cyan
        try {
            $null = Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser -ErrorAction Stop
            Write-Host "NuGet provider installed successfully" -ForegroundColor Green
        } catch {
            Write-Warning "Failed to install NuGet provider: $_"
            return $false
        }
    }

    # Check and install PowerShellGet if needed
    $psGetModule = Get-Module -Name PowerShellGet -ListAvailable | 
    Sort-Object Version -Descending | 
    Select-Object -First 1

    if (-not $psGetModule -or $psGetModule.Version -lt [Version]"2.2.5") {
        Write-Host "Installing/Updating PowerShellGet module..." -ForegroundColor Cyan
        try {
            # Remove any existing module to avoid conflicts
            Remove-Module -Name PowerShellGet -Force -ErrorAction SilentlyContinue
            
            # Install the latest version
            $null = Install-Module -Name PowerShellGet -Force -AllowClobber -Scope CurrentUser -SkipPublisherCheck -ErrorAction Stop
            
            # Force import the new version
            Remove-Module -Name PowerShellGet -Force -ErrorAction SilentlyContinue
            Import-Module PowerShellGet -Force -ErrorAction Stop
            
            Write-Host "PowerShellGet installed/updated successfully" -ForegroundColor Green
        } catch {
            Write-Warning "Failed to install/update PowerShellGet: $_"
            return $false
        }
    } else {
        # Make sure we're using the latest version
        try {
            Import-Module PowerShellGet -Force -ErrorAction Stop
        } catch {
            Write-Warning "Failed to import PowerShellGet: $_"
            return $false
        }
    }

    return $true
}
