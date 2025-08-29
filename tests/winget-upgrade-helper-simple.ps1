<#
.SYNOPSIS
    Winget Upgrade Helper - A simple PowerShell wrapper for winget upgrade.
.DESCRIPTION
    This script provides a simplified interface to winget upgrade with automatic admin elevation
    when needed for installation operations.
.PARAMETER List
    List available updates (default action if no other action is specified).
.PARAMETER InstallAll
    Install all available updates.
.PARAMETER Install
    Install specific updates by ID or name (supports wildcards).
.PARAMETER Source
    Filter updates by source. Valid values: winget, msstore, msstore, etc.
.PARAMETER Force
    Skip confirmation prompts during installation.
.PARAMETER WhatIf
    Show what would happen if the command runs without making changes.
.EXAMPLE
    .\winget-upgrade-helper-simple.ps1
    Lists all available updates.
.EXAMPLE
    .\winget-upgrade-helper-simple.ps1 -List -Source winget
    Lists updates available from winget source only.
.EXAMPLE
    .\winget-upgrade-helper-simple.ps1 -InstallAll -WhatIf
    Shows what would be installed without making changes.
.EXAMPLE
    .\winget-upgrade-helper-simple.ps1 -Install "*Visual Studio*" -Force
    Installs all updates matching the pattern without confirmation.
#>

#Requires -Version 7.0

param(
    [Parameter(ParameterSetName='ListUpdates', Position=0)]
    [switch]$List,
    
    [Parameter(ParameterSetName='InstallAll', Mandatory=$true)]
    [switch]$InstallAll,
    
    [Parameter(ParameterSetName='InstallSpecific', Mandatory=$true)]
    [string[]]$Install,
    
    [Parameter()]
    [string]$Source,
    
    [Parameter()]
    [switch]$Force,
    
    [Parameter()]
    [switch]$WhatIf
)

# Set error action preference
$ErrorActionPreference = 'Stop'

# Winget path
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Check if running as administrator
function Test-IsAdmin {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Main function to run winget commands
function Invoke-WingetCommand {
    param(
        [string[]]$Arguments,
        [switch]$RequireAdmin = $false
    )
    
    # Build command line
    $processArgs = @(
        '--disable-interactivity',
        '--accept-source-agreements'
    ) + $Arguments
    
    # Add source filter if specified
    if ($Source) {
        $processArgs += '--source', $Source
    }
    
    # Add WhatIf if specified
    if ($WhatIf) {
        $processArgs += '--whatif'
    }
    
    # Add Force if specified
    if ($Force) {
        $processArgs += '--force'
    }
    
    # Check if admin is required but not running as admin
    if ($RequireAdmin -and -not (Test-IsAdmin)) {
        $processArgs = $processArgs | ForEach-Object { 
            if ($_ -match '\s') { "`"$_`"" } else { $_ } 
        }
        $processArgs = $processArgs -join ' '
        
        $process = Start-Process -FilePath $wingetPath -ArgumentList $processArgs -Verb RunAs -Wait -PassThru -NoNewWindow
        return $process.ExitCode
    }
    
    # Run normally
    & $wingetPath $processArgs
    return $LASTEXITCODE
}

try {
    # Default to list if no action specified
    if (-not ($InstallAll -or $Install)) {
        $List = $true
    }
    
    # Process commands
    if ($List) {
        # Just pass through the list command
        $exitCode = Invoke-WingetCommand -Arguments @('upgrade')
        exit $exitCode
    }
    elseif ($InstallAll) {
        # Install all updates
        $exitCode = Invoke-WingetCommand -Arguments @('upgrade', '--all') -RequireAdmin
        exit $exitCode
    }
    elseif ($Install) {
        # Install specific packages
        foreach ($package in $Install) {
            $exitCode = Invoke-WingetCommand -Arguments @('upgrade', '--id', $package) -RequireAdmin
            if ($exitCode -ne 0) {
                Write-Warning "Failed to install package: $package"
            }
        }
        exit $exitCode
    }
}
catch {
    Write-Error "An error occurred: $_"
    exit 1
}
