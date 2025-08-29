# Check PowerShell environment and winget availability
Write-Host "=== Environment Check ===" -ForegroundColor Cyan

# Check PowerShell version
$psVersion = $PSVersionTable.PSVersion
Write-Host "PowerShell Version: $psVersion" -ForegroundColor Green

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
Write-Host "Running as Administrator: $isAdmin" -ForegroundColor $(if ($isAdmin) { 'Green' } else { 'Yellow' })

# Check winget installation
Write-Host "`n=== Checking winget ===" -ForegroundColor Cyan
$wingetPath = $null

# Check common winget locations
$wingetPaths = @(
    "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe",
    "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe"
)

foreach ($path in $wingetPaths) {
    $resolvedPath = Resolve-Path $path -ErrorAction SilentlyContinue
    if ($resolvedPath) {
        $wingetPath = $resolvedPath
        break
    }
}

if ($wingetPath) {
    Write-Host "winget found at: $wingetPath" -ForegroundColor Green
    
    # Try to get winget version
    try {
        $wingetVersion = & $wingetPath --version 2>&1
        Write-Host "winget version: $wingetVersion" -ForegroundColor Green
    } catch {
        Write-Host "Error getting winget version: $_" -ForegroundColor Red
    }
} else {
    Write-Host "winget not found in standard locations" -ForegroundColor Red
}

# Check PATH environment variable
Write-Host "`n=== Checking PATH ===" -ForegroundColor Cyan
$pathDirs = $env:PATH -split ';' | Where-Object { $_ -ne '' }
Write-Host "PATH contains ${$pathDirs.Count} directories" -ForegroundColor Green

# Check if winget is in PATH
$wingetInPath = $pathDirs | Where-Object { 
    Test-Path (Join-Path $_ 'winget.exe') 
}

if ($wingetInPath) {
    Write-Host "winget is in PATH at: $wingetInPath" -ForegroundColor Green
} else {
    Write-Host "winget is NOT in PATH" -ForegroundColor Red
}

# Check AppxPackage
Write-Host "`n=== Checking AppxPackage ===" -ForegroundColor Cyan
try {
    $appx = Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction Stop
    if ($appx) {
        Write-Host "App Installer package found:" -ForegroundColor Green
        $appx | Format-List -Property Name, Version, InstallLocation, PackageFullName
    } else {
        Write-Host "App Installer package not found" -ForegroundColor Red
    }
} catch {
    Write-Host "Error checking AppxPackage: $_" -ForegroundColor Red
}

Write-Host "`nEnvironment check complete." -ForegroundColor Cyan
