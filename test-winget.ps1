# Simple test script for winget functionality

# Function to test winget command
function Test-WingetCommand {
    param (
        [string]$Command,
        [string[]]$Arguments
    )
    
    Write-Host "Testing command: winget $Command $($Arguments -join ' ')" -ForegroundColor Cyan
    
    $processInfo = New-Object System.Diagnostics.ProcessStartInfo
    $processInfo.FileName = "$env:LOCALAPPDATA\Microsoft\WindowsApps\winget.exe"
    $processInfo.Arguments = "$Command $($Arguments -join ' ')"
    $processInfo.RedirectStandardOutput = $true
    $processInfo.RedirectStandardError = $true
    $processInfo.UseShellExecute = $false
    $processInfo.CreateNoWindow = $true
    
    $process = New-Object System.Diagnostics.Process
    $process.StartInfo = $processInfo
    
    try {
        $process.Start() | Out-Null
        $stdout = $process.StandardOutput.ReadToEnd()
        $stderr = $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        
        Write-Host "Exit Code: $($process.ExitCode)" -ForegroundColor Yellow
        
        if (-not [string]::IsNullOrEmpty($stdout)) {
            Write-Host "Standard Output:" -ForegroundColor Green
            $stdout
        }
        
        if (-not [string]::IsNullOrEmpty($stderr)) {
            Write-Host "Standard Error:" -ForegroundColor Red
            $stderr
        }
        
    } catch {
        Write-Host "Error executing command: $_" -ForegroundColor Red
    }
}

# Test basic winget commands
Write-Host "=== Testing Winget Commands ===" -ForegroundColor Cyan

# Test 1: Check winget version
Test-WingetCommand -Command "--version"

# Test 2: Get winget info
Test-WingetCommand -Command "--info"

# Test 3: List available updates
Test-WingetCommand -Command "upgrade" -Arguments @("--include-unknown", "--accept-source-agreements")

# Test 4: List installed packages
Test-WingetCommand -Command "list" -Arguments @("--accept-source-agreements")

Write-Host "=== Test Complete ===" -ForegroundColor Cyan
