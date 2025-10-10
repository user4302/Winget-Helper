function Invoke-ViewLogs {
    Write-Host "`n=== View Logs ===" -ForegroundColor Yellow
    
    if (-not (Test-Path -Path $script:logDir)) {
        Write-Host "No logs directory found." -ForegroundColor Yellow
        return
    }
    
    $logFiles = Get-ChildItem -Path $script:logDir -Filter "winget-helper_*.log" | 
    Sort-Object LastWriteTime -Descending | 
    Select-Object Name, LastWriteTime, @{Name = "SizeMB"; Expression = { "{0:N2}" -f ($_.Length / 1MB) } }
    if ($logFiles.Count -eq 0) {
        Write-Host "No log files found in $($script:logDir)" -ForegroundColor Yellow
        return
    }
    
    Write-Host "`nRecent log files (showing 10 most recent):" -ForegroundColor Cyan
    $i = 1
    $logFiles | Select-Object -First 10 | ForEach-Object {
        Write-Host ("{0,2}. {1,-30} {2,-20} {3,6}MB" -f $i, $_.Name, ($_.LastWriteTime.ToString('dd-MMM-yy hh:mm:ss tt')), $_.SizeMB)
        $i++
    }
    
    $selection = Read-Host "`nEnter the number of the log file to view (1-10), 'all' to view all logs, or press Enter to cancel"
    
    if ([string]::IsNullOrEmpty($selection) -or $selection.Trim() -eq '') {
        Write-Host "Operation cancelled by user." -ForegroundColor Yellow
        return
    }
    
    if ($selection -eq 'all') {
        $selectedFiles = $logFiles
    }
    elseif ([int]::TryParse($selection, [ref]$null) -and [int]$selection -ge 1 -and [int]$selection -le 10) {
        $selectedFiles = $logFiles | Select-Object -First $selection | Select-Object -Last 1
    }
    else {
        Write-Host "Invalid selection. Please enter a number between 1 and 10, 'all', or press Enter to cancel." -ForegroundColor Red
        return
    }
    
    foreach ($logFile in $selectedFiles) {
        $logPath = Join-Path -Path $script:logDir -ChildPath $logFile.Name
        
        Write-Host "`nViewing log: $($logFile.Name) (Last Modified: $($logFile.LastWriteTime))" -ForegroundColor Cyan
        Write-Host "----------------------------------------------------------------------------------------" -ForegroundColor Cyan
        
        try {
            Get-Content -Path $logPath -Tail 50 | ForEach-Object {
                if ($_ -match '\\[ERROR\\]') {
                    Write-Host $_ -ForegroundColor Red
                }
                elseif ($_ -match '\\[WARNING\\]') {
                    Write-Host $_ -ForegroundColor Yellow
                }
                elseif ($_ -match '\\[INFO\\]') {
                    Write-Host $_ -ForegroundColor White
                }
                elseif ($_ -match '\\[DEBUG\\]|\\[VERBOSE\\]') {
                    Write-Host $_ -ForegroundColor Gray
                }
                else {
                    Write-Host $_
                }
            }
        }
        catch {
            Write-Host "Error reading log file: $_" -ForegroundColor Red
        }
        
        Write-Host "`nEnd of log: $($logFile.Name)" -ForegroundColor Cyan
        
        if ((Read-Host "`nShow full log? (Y/N)") -eq 'Y') {
            try {
                Get-Content -Path $logPath | ForEach-Object {
                    if ($_ -match '\\[ERROR\\]') {
                        Write-Host $_ -ForegroundColor Red
                    }
                    elseif ($_ -match '\\[WARNING\\]') {
                        Write-Host $_ -ForegroundColor Yellow
                    }
                    elseif ($_ -match '\\[INFO\\]') {
                        Write-Host $_ -ForegroundColor White
                    }
                    elseif ($_ -match '\\[DEBUG\\]|\\[VERBOSE\\]') {
                        Write-Host $_ -ForegroundColor Gray
                    }
                    else {
                        Write-Host $_
                    }
                } | Out-Host -Paging
            }
            catch {
                Write-Host "Error reading log file: $_" -ForegroundColor Red
            }
        }
    }
}