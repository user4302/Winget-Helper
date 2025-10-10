function Pause-ForUser {
    Write-Log "Pausing for user input" -Level DEBUG
    Write-Host "`nPress any key to continue..."
    $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    Write-Log "User continued" -Level DEBUG
}