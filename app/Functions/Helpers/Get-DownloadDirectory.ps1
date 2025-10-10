function Get-DownloadDirectory {
    try {
        $downloadsPath = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
    }
    catch {
        $downloadsPath = [System.Environment]::GetFolderPath('UserProfile') + '\Downloads'
    }
    
    $defaultDir = Join-Path -Path $downloadsPath -ChildPath 'winget'
    
    Write-Host "`nEnter download directory (default: $defaultDir)" -ForegroundColor Cyan
    $userInput = Read-Host "Press Enter to use default or enter a custom path"
    
    $downloadDir = if ([string]::IsNullOrWhiteSpace($userInput)) { 
        $defaultDir 
    }
    else { 
        $userInput 
    }
    
    if (-not (Test-Path -Path $downloadDir)) {
        try {
            New-Item -ItemType Directory -Path $downloadDir -Force | Out-Null
            Write-Host "Created directory: $downloadDir" -ForegroundColor Green
        }
        catch {
            Write-Host "Failed to create directory: $_" -ForegroundColor Red
            return $null
        }
    }
    
    return $downloadDir
}