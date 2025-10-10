function Invoke-ExportUpdatesToCsv {
    Write-Host "`n=== Export Updates to CSV ===" -ForegroundColor Yellow
    $updates = Get-AvailableUpdates
    
    if ($updates.Count -eq 0) {
        Write-Host "No updates available to export." -ForegroundColor Yellow
        return
    }
    
    try {
        $downloadsPath = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
    }
    catch {
        $downloadsPath = [System.Environment]::GetFolderPath('UserProfile') + '\Downloads'
    }
    
    $wingetFolder = Join-Path $downloadsPath "Winget"
    
    if (-not (Test-Path $wingetFolder)) {
        try {
            New-Item -ItemType Directory -Path $wingetFolder -Force | Out-Null
            Write-Host "Created directory: $wingetFolder" -ForegroundColor Green
        }
        catch {
            Write-Host "Failed to create directory: $_" -ForegroundColor Red
            return
        }
    }
    
    $defaultPath = Join-Path $wingetFolder "winget_updates_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
    $exportPath = Read-Host "Enter export file path (leave empty for default)`n[$defaultPath]"
    
    if ([string]::IsNullOrWhiteSpace($exportPath)) {
        $exportPath = $defaultPath
    }
    elseif (-not $exportPath.EndsWith('.csv')) {
        $exportPath = "$exportPath.csv"
    }
    
    try {
        $updates | Select-Object Name, Id, Version, Available, Source | 
        Export-Csv -Path $exportPath -NoTypeInformation -Encoding UTF8
        Write-Host "Successfully exported $($updates.Count) updates to: $exportPath" -ForegroundColor Green
    }
    catch {
        Write-Host "Error exporting updates: $_" -ForegroundColor Red
    }
}