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
            $headerFound = $false
            $dividerFound = $false
            
            foreach ($line in $output) {
                $line = $line.Trim()
                
                # Skip empty lines and progress indicators
                if ([string]::IsNullOrWhiteSpace($line) -or $line -match '^[\s|\\/-]+$') {
                    continue
                }
                
                # Look for the header line
                if (-not $headerFound -and $line.StartsWith('Name')) {
                    $headerFound = $true
                    continue
                }
                
                # Look for the divider line (after header)
                if ($headerFound -and -not $dividerFound -and $line -match '^-+$') {
                    $dividerFound = $true
                    continue
                }
                
                # Only process lines after header and divider
                if ($headerFound -and $dividerFound) {
                    # Parse fixed-width columns based on observed format
                    # Name (40 chars), Id (30 chars), Version (15 chars), Available (15 chars), Source (rest)
                    $name = $line.Substring(0, [Math]::Min(40, $line.Length)).Trim()
                    $id = ''
                    $version = ''
                    $available = ''
                    $source = ''
                    
                    if ($line.Length -gt 40) {
                        $id = $line.Substring(40, [Math]::Min(30, $line.Length - 40)).Trim()
                    }
                    
                    if ($line.Length -gt 70) {
                        $version = $line.Substring(70, [Math]::Min(15, $line.Length - 70)).Trim()
                    }
                    
                    if ($line.Length -gt 85) {
                        $available = $line.Substring(85, [Math]::Min(15, $line.Length - 85)).Trim()
                    }
                    
                    if ($line.Length -gt 100) {
                        $source = $line.Substring(100).Trim()
                    }
                    
                    # Only add if we have valid data
                    if ($name -and $id) {
                        $update = [PSCustomObject]@{
                            Name     = $name
                            Id       = $id
                            Version  = $version
                            Available = $available
                            Source   = $source
                        }
                        $updates += $update
                    }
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
Write-Host "$(('=' * 30))`n" -ForegroundColor Cyan

# Check for winget availability
if (-not (Test-WingetAvailable)) {
    Write-Host "Error: Winget is not installed or not in PATH." -ForegroundColor Red
    Write-Host "Please install the Windows Package Manager (winget) from the Microsoft Store." -ForegroundColor Yellow
    exit 1
}

# Check for available updates
Write-Host "Checking for available updates..." -ForegroundColor Yellow
$updates = Get-WingetUpdates

if ($null -eq $updates) {
    Write-Host "An error occurred while checking for updates." -ForegroundColor Red
    exit 1
}

if ($updates.Count -eq 0) {
    Write-Host "No updates available. Your system is up to date!" -ForegroundColor Green
    exit 0
}

# Display available updates
Write-Host "`nFound $($updates.Count) available updates:" -ForegroundColor Green

# Format the output with aligned columns
$format = @{Expression={$_.Name}; Label="Name"; Width=40; Alignment="Left"},
          @{Expression={$_.Version}; Label="Current"; Width=15; Alignment="Left"},
          @{Expression={$_.Available}; Label="Available"; Width=15; Alignment="Left"},
          @{Expression={$_.Source}; Label="Source"; Width=20; Alignment="Left"}

$updates | Format-Table -Property $format -Wrap

# Display summary
$totalUpdates = $updates.Count
$wingetUpdates = ($updates | Where-Object { $_.Source -eq 'winget' }).Count

Write-Host "`nUpdate Summary:" -ForegroundColor Cyan
Write-Host "- Total updates: $totalUpdates"
Write-Host "- From winget: $wingetUpdates"

# End of script
Write-Host "`nRun with -Verbose for more detailed information." -ForegroundColor DarkGray
Write-Host "Done!" -ForegroundColor Green

#endregion
