function Install-PowerShellGet {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    try {
        # Check if already installed
        if (Get-Module -ListAvailable -Name PowerShellGet) {
            Write-Verbose "PowerShellGet is already installed"
            return $true
        }

        Write-Host "PowerShellGet module not found. Installing..." -ForegroundColor Yellow
        
        # Set TLS 1.2 for secure download
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

        # Install based on PowerShell version
        if ($PSVersionTable.PSVersion.Major -eq 5) {
            Write-Host "Installing NuGet package provider..." -ForegroundColor Cyan
            $null = Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Force -Scope CurrentUser
            
            Write-Host "Installing PowerShellGet..." -ForegroundColor Cyan
            $null = Install-Module -Name PowerShellGet -Force -AllowClobber -Scope CurrentUser -SkipPublisherCheck
        }
        else {
            # For PowerShell 6+
            Write-Host "Installing PowerShellGet for PowerShell Core..." -ForegroundColor Cyan
            $null = Install-Module -Name PowerShellGet -Force -AllowClobber -Scope CurrentUser -SkipPublisherCheck
        }

        # Verify installation
        if (Get-Module -ListAvailable -Name PowerShellGet) {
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
