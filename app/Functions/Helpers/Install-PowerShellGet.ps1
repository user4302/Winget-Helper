function Install-PowerShellGet {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        # Check if already installed and can be imported
        if (Get-Module -ListAvailable -Name PowerShellGet -ErrorAction SilentlyContinue) {
            try {
                Import-Module PowerShellGet -Force -ErrorAction Stop
                Write-Verbose "PowerShellGet is already installed and imported"
                return $true
            }
            catch {
                Write-Verbose "PowerShellGet found but failed to import: $_"
                # Continue with installation
            }
        }

        Write-Host "PowerShellGet module not found or needs update. Installing..." -ForegroundColor Yellow
        
        # Set TLS 1.2 for secure download
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

        # Install NuGet provider if needed
        if (-not (Get-PackageProvider -Name NuGet -ErrorAction SilentlyContinue)) {
            Write-Host "installing NuGet package provider..." -ForegroundColor Cyan
            $null = Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser -ErrorAction Stop
        }

        # Force import PackageManagement to ensure latest version
        Remove-Module -Name PackageManagement -ErrorAction SilentlyContinue
        Import-Module PackageManagement -Force -ErrorAction Stop

        # Install PowerShellGet
        Write-Host "installing PowerShellGet..." -ForegroundColor Cyan
        $null = Install-Module -Name PowerShellGet -Force -AllowClobber -Scope CurrentUser -SkipPublisherCheck -ErrorAction Stop

        # Force import the new module
        Remove-Module -Name PowerShellGet -ErrorAction SilentlyContinue
        Import-Module PowerShellGet -Force -ErrorAction Stop

        # Verify installation
        if (Get-Command -Name Install-Module -ErrorAction SilentlyContinue) {
            Write-Host "PowerShellGet installed successfully." -ForegroundColor Green
            return $true
        }
        
        throw "Failed to verify PowerShellGet installation"
    }
    catch {
        Write-Error "Failed to install PowerShellGet: $_"
        return $false
    }
}
