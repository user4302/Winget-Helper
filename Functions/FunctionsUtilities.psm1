# Function to log messages to a file
function Write-Log {
    param (
        [string]$Message,
        [string]$Tag
    )
    $timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $logMessage = "[$timestamp][$Tag] $Message"
    $logDirectory = Join-Path -Path (Get-Location) -ChildPath "logs"
    if (-Not (Test-Path -Path $logDirectory)) {
        New-Item -ItemType Directory -Path $logDirectory | Out-Null
    }
    $logFile = Join-Path -Path $logDirectory -ChildPath "$(Get-Date -Format 'yyyyMMdd').log"
    $logMessage | Out-File -FilePath $logFile -Append -Encoding UTF8
}

# Function to get the actual Downloads folder path
function Get-DownloadsFolderPath {
    $shell = New-Object -ComObject Shell.Application
    $downloadsFolder = $shell.Namespace('shell:Downloads').Self.Path
    Write-Log "Downloads folder path: $downloadsFolder" "system"
    return $downloadsFolder
}

Export-ModuleMember -Function Write-Log, Get-DownloadsFolderPath