function Write-Log {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        
        [Parameter(Mandatory = $false)]
        [ValidateSet('INFO', 'WARNING', 'ERROR', 'DEBUG', 'VERBOSE')]
        [string]$Level = 'INFO',
        
        [Parameter(Mandatory = $false)]
        [switch]$NoConsoleOutput
    )
    
    $timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $logMessage = "[$timestamp] [$Level] $Message"
    
    # Add to log file
    try {
        Add-Content -Path $script:logFile -Value $logMessage -ErrorAction Stop
    }
    catch {
        # If we can't write to the log file, try to create it
        try {
            $null = New-Item -Path $script:logFile -ItemType File -Force
            Add-Content -Path $script:logFile -Value $logMessage -ErrorAction Stop
        }
        catch {
            # If we still can't write to the log file, write to the console
            Write-Host "[ERROR] Failed to write to log file: $_" -ForegroundColor Red
            $NoConsoleOutput = $false
        }
    }
    
    # Skip debug messages if debug logging is disabled
    if ($Level -eq 'DEBUG' -and -not $script:EnableDebugLogging) {
        return
    }
    
    # Write to console based on level if not suppressed
    if (-not $NoConsoleOutput) {
        switch ($Level) {
            'ERROR' { Write-Host $logMessage -ForegroundColor Red }
            'WARNING' { Write-Host $logMessage -ForegroundColor Yellow }
            'INFO' { Write-Host $logMessage -ForegroundColor White }
            'DEBUG' { 
                if ($script:EnableDebugLogging) {
                    Write-Host $logMessage -ForegroundColor Gray 
                }
            }
            'VERBOSE' { Write-Host $logMessage -ForegroundColor DarkGray }
            default { Write-Host $logMessage }
        }
    }
    
    # Also write to verbose stream if enabled
    if ($VerbosePreference -ne 'SilentlyContinue' -and $Level -eq 'VERBOSE') {
        Write-Verbose $Message
    }
    
    # Also write to debug stream if enabled
    if ($DebugPreference -ne 'SilentlyContinue' -and $Level -eq 'DEBUG' -and $script:EnableDebugLogging) {
        Write-Debug $Message
    }
}