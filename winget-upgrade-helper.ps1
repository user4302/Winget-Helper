# Winget Upgrade Helper - Simple Version
# Lists available winget upgrades with a basic menu

# Set error action preference
$ErrorActionPreference = 'Stop'

# Winget path
$wingetPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"

# Function to get available updates as objects
function Get-AvailableUpdates {
    $output = & $wingetPath upgrade --disable-interactivity --accept-source-agreements
    $updates = @()
    
    # Skip the header lines (first 2 lines)
    for ($i = 2; $i -lt $output.Count; $i++) {
        $line = $output[$i].Trim()
        if ($line -match '^(.+?)\s{2,}(.+?)\s{2,}(\S+)\s+(\S+)\s*$') {
            $updates += [PSCustomObject]@{
                Name    = $matches[1].Trim()
                Id      = $matches[2].Trim()
                Version = $matches[3].Trim()
                Available = $matches[4].Trim()
            }
        }
    }
    
    return $updates
}

# Function to install specific packages
function Install-SelectedPackages {
    param(
        [Parameter(Mandatory=$true)]
        [array]$Packages
    )
    
    foreach ($pkg in $Packages) {
        Write-Host "`n=== Installing $($pkg.Name) ($($pkg.Id))... ===" -ForegroundColor Yellow
        & $wingetPath upgrade --id $pkg.Id --disable-interactivity --accept-source-agreements
    }
}

# Check if winget is available
if (-not (Test-Path $wingetPath)) {
    Write-Host "Error: Winget not found at $wingetPath" -ForegroundColor Red
    Write-Host "Please install winget first: https://learn.microsoft.com/en-us/windows/package-manager/winget/"
    exit 1
}

# Clear the screen
Clear-Host

# Show menu
function Show-Menu {
    param (
        [string]$Title = 'Winget Upgrade Helper'
    )
    
    Write-Host "`n===== $Title =====" -ForegroundColor Cyan
    Write-Host "1. List available updates"
    Write-Host "2. Install specific updates"
    Write-Host "3. Install all updates"
    Write-Host "4. Check winget version"
    Write-Host "Q. Quit"
}

try {
    # Main loop
    do {
        Show-Menu
        $selection = Read-Host "`nPlease make a selection"
        
        switch ($selection) {
            '1' {
                Write-Host "`n=== Checking for updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --disable-interactivity --accept-source-agreements
            }
            '2' {
                Write-Host "`n=== Select packages to install ===" -ForegroundColor Yellow
                $updates = Get-AvailableUpdates
                
                if ($updates.Count -eq 0) {
                    Write-Host "No updates available." -ForegroundColor Yellow
                    continue
                }
                
                # Display available updates with numbers
                for ($i = 0; $i -lt $updates.Count; $i++) {
                    Write-Host "$($i + 1). $($updates[$i].Name) ($($updates[$i].Id)) - $($updates[$i].Version) -> $($updates[$i].Available)"
                }
                
                # Get user selection
                $choices = Read-Host "`nEnter package numbers to install (comma-separated, e.g., 1,3,5) or 'A' for all"
                
                $selectedPackages = @()
                
                if ($choices -eq 'A' -or $choices -eq 'a') {
                    $selectedPackages = $updates
                } else {
                    $indices = $choices -split ',' | ForEach-Object { [int]$_.Trim() - 1 }
                    foreach ($index in $indices) {
                        if ($index -ge 0 -and $index -lt $updates.Count) {
                            $selectedPackages += $updates[$index]
                        }
                    }
                }
                
                if ($selectedPackages.Count -gt 0) {
                    Install-SelectedPackages -Packages $selectedPackages
                } else {
                    Write-Host "No valid packages selected." -ForegroundColor Yellow
                }
            }
            '3' {
                Write-Host "`n=== Installing all updates... ===" -ForegroundColor Yellow
                & $wingetPath upgrade --all --disable-interactivity --accept-source-agreements
            }
            '4' {
                Write-Host "`n=== Winget Version ===" -ForegroundColor Yellow
                & $wingetPath --version
            }
            'q' { break }
            default { 
                Write-Host "Invalid selection, please try again." -ForegroundColor Red 
                continue
            }
        }
        
        if ($selection -ne 'q') {
            Write-Host "`nPress any key to continue..."
            $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
        }
        
    } while ($selection -ne 'q')
    
    Write-Host "`nThank you for using Winget Upgrade Helper!" -ForegroundColor Green
} catch {
    Write-Host "`nAn error occurred: $_" -ForegroundColor Red
    exit 1
}
