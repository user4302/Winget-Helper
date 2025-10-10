function Invoke-CheckWingetVersion {
    try {
        $version = & $script:wingetPath --version 2>&1
        Write-Host "`nWinget version: $version" -ForegroundColor Green
    }
    catch {
        Write-Host "`nFailed to get winget version: $_" -ForegroundColor Red
    }
}