function Get-DownloadsFolder {
    try {
        return (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
    }
    catch {
        return [System.Environment]::GetFolderPath('UserProfile') + '\Downloads'
    }
}