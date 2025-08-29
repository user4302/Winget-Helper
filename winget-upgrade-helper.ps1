<#
.SYNOPSIS
    Winget Upgrade Helper - A PowerShell module to manage Windows package updates using winget.
.DESCRIPTION
    This script provides a user-friendly interface to check and install available updates using Windows Package Manager (winget).
.NOTES
    Version: 0.1.0
    Author: Your Name
#>

#Requires -Version 7.0
#Requires -RunAsAdministrator

[CmdletBinding()]
param()

#region Script Variables
$script:VERSION = "0.1.0"
$script:WINGET_PATH = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
#endregion

#region Functions

<#
.SYNOPSIS
    Checks if winget is available on the system.
.DESCRIPTION
    Verifies if winget is installed and accessible.
.OUTPUTS
    [bool] Returns $true if winget is available, $false otherwise.
#>
function Test-WingetAvailable {
    [CmdletBinding()]
    param()
    
    try {
        if (-not (Test-Path -Path $script:WINGET_PATH -PathType Leaf)) {
            Write-Verbose "Winget not found at $($script:WINGET_PATH)"
            return $false
        }
        
        $wingetVersion = & $script:WINGET_PATH --version 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Verbose "Winget version: $wingetVersion"
            return $true
        }
        return $false
    }
    catch {
        Write-Verbose "Error checking winget availability: $_"
        return $false
    }
}

<#
.SYNOPSIS
    Gets a list of available updates from winget.
.DESCRIPTION
    Retrieves a list of packages that have available updates from winget.
.OUTPUTS
    [PSCustomObject[]] Array of objects containing update information.
#>
function Get-WingetUpdates {
    [CmdletBinding()]
    [OutputType([PSCustomObject[]])]
    param()
    
    begin {
        if (-not (Test-WingetAvailable)) {
            Write-Error "Winget is not available. Please install Windows Package Manager (winget) first."
            return
        }
        
        Write-Verbose "Checking for available updates..."
    }
    
    process {
        try {
            # Run winget upgrade command with --disable-interactivity to avoid progress bars
            $output = & $script:WINGET_PATH upgrade --disable-interactivity --accept-source-agreements 2>&1
            
            if ($LASTEXITCODE -ne 0) {
                $errorOutput = $output -join "`n"
                throw ("Winget command failed with exit code {0}: {1}" -f $LASTEXITCODE, $errorOutput)
            }
            
            # Process the output to extract update information
            $updates = @()
            
            foreach ($line in $output) {
                $line = $line.Trim()
                
                # Skip empty lines and summary lines
                if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith("---") -or $line.StartsWith("Name")) {
                    continue
                }
                
                # Extract package information (simplified for now)
                if ($line -match '^(.+?)\s{2,}(.+?)\s{2,}(.+?)\s{2,}(.+?)$') {
                    $update = [PSCustomObject]@{
                        Name    = $Matches[1].Trim()
                        Id      = $Matches[2].Trim()
                        Version = $Matches[3].Trim()
                        Available = $Matches[4].Trim()
                    }
                    $updates += $update
                }
            }
            
            return $updates
        }
        catch {
            Write-Error "Failed to get winget updates: $_"
            return $null
        }
    }
}

#endregion

#region Main Script

# Display script header
Write-Host "`nWinget Upgrade Helper v$VERSION" -ForegroundColor Cyan
Write-Host "==============================`n" -ForegroundColor Cyan

# Check for available updates
Write-Host "Checking for available updates..." -ForegroundColor Yellow
$updates = Get-WingetUpdates

if ($null -eq $updates -or $updates.Count -eq 0) {
    Write-Host "No updates available or an error occurred while checking for updates." -ForegroundColor Yellow
    exit 0
}

# Display available updates
Write-Host "`nAvailable Updates ($($updates.Count)):" -ForegroundColor Green
$updates | Format-Table -AutoSize -Property Name, Version, Available

# End of script
Write-Host "`nDone!" -ForegroundColor Green

#endregion
