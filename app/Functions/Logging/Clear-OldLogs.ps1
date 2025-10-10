function Clear-OldLogs {
    [CmdletBinding()]
    param(
        [int]$DaysToKeep = 30
    )
    
    try {
        $cutoffDate = (Get-Date).AddDays(-$DaysToKeep)
        $oldLogs = Get-ChildItem -Path $script:logDir -Filter "winget-helper_*.log" | 
        Where-Object { $_.LastWriteTime -lt $cutoffDate }
        
        if ($oldLogs.Count -gt 0) {
            Write-Log "Cleaning up $($oldLogs.Count) log files older than $DaysToKeep days" -Level INFO
            $oldLogs | Remove-Item -Force -ErrorAction SilentlyContinue
        }
    }
    catch {
        Write-Log "Error cleaning up old log files: $_" -Level ERROR
    }
}