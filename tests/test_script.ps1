# Test script for winget-upgrade-helper-simple.ps1

# Enable strict mode
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Function to display test results
function Show-TestResult {
    param([string]$TestName, [bool]$Passed, [string]$Message = '')
    $color = if ($Passed) { 'Green' } else { 'Red' }
    $status = if ($Passed) { 'PASSED' } else { 'FAILED' }
    Write-Host "[$status] $TestName" -ForegroundColor $color
    if (-not [string]::IsNullOrEmpty($Message)) {
        Write-Host "  $Message" -ForegroundColor $color
    }
}

try {
    $scriptPath = ".\winget-upgrade-helper-simple.ps1"
    
    # Test 1: Check script syntax
    Write-Host "`n=== Checking script syntax ===" -ForegroundColor Cyan
    try {
        $scriptContent = Get-Content -Path $scriptPath -Raw -ErrorAction Stop
        $parseErrors = $null
        $tokens = $null
        
        $null = [System.Management.Automation.Language.Parser]::ParseInput(
            $scriptContent, 
            [ref]$tokens, 
            [ref]$parseErrors
        )
        
        if ($parseErrors) {
            $parseErrors | ForEach-Object {
                Write-Host "  [ERROR] Line $($_.Extent.StartLineNumber): $($_.Message)" -ForegroundColor Red
            }
            throw "Script contains syntax errors"
        }
        Show-TestResult -TestName "Script syntax check" -Passed $true
    } catch {
        Show-TestResult -TestName "Script syntax check" -Passed $false -Message $_
        throw
    }
    
    # Test 2: Test listing updates
    Write-Host "`n=== Testing update listing ===" -ForegroundColor Cyan
    try {
        $output = & $scriptPath -List
        if ($LASTEXITCODE -eq 0) {
            Show-TestResult -TestName "List updates" -Passed $true -Message "Successfully listed updates"
            # Show first few lines of output
            $output | Select-Object -First 10 | ForEach-Object { Write-Host "  $_" }
            if ($output.Count -gt 10) {
                Write-Host "  ... (output truncated)" -ForegroundColor DarkGray
            }
        } else {
            Show-TestResult -TestName "List updates" -Passed $false -Message "Exit code: $LASTEXITCODE"
        }
    } catch {
        Show-TestResult -TestName "List updates" -Passed $false -Message $_
    }
    
    # Test 3: Test WhatIf mode
    Write-Host "`n=== Testing WhatIf mode ===" -ForegroundColor Cyan
    try {
        $output = & $scriptPath -InstallAll -WhatIf
        if ($LASTEXITCODE -eq 0) {
            Show-TestResult -TestName "WhatIf mode" -Passed $true -Message "WhatIf mode works"
        } else {
            Show-TestResult -TestName "WhatIf mode" -Passed $false -Message "Exit code: $LASTEXITCODE"
        }
    } catch {
        Show-TestResult -TestName "WhatIf mode" -Passed $false -Message $_
    }
    
    Write-Host "`n=== Test Summary ===" -ForegroundColor Cyan
    Write-Host "Note: Some tests may be skipped or show warnings if winget is not properly configured."
    Write-Host "For a complete test, run with admin privileges to test installation features."
    
} catch {
    Write-Host "`n=== TEST FAILED ===" -ForegroundColor Red
    Write-Host "Error: $_" -ForegroundColor Red
    Write-Host "Stack Trace: $($_.ScriptStackTrace)" -ForegroundColor DarkGray
    exit 1
}
