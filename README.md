# Winget Upgrade Helper

[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)](CHANGELOG.md)

A powerful PowerShell script to help manage Windows package updates using winget with an intuitive interface and advanced features.

## Features

- ✅ Check for available updates across all sources
- 📋 List updates in a clean, readable table format
- 🔍 Filter updates by source (winget, Microsoft Store, etc.)
- ⚡ Install all updates or specific updates
- 🎯 Interactive mode for selecting updates to install
- 📊 Detailed update summary and statistics
- 🛡️ Safety features like `-WhatIf` and `-Force` parameters
- 📝 Comprehensive logging and error handling

## Prerequisites

- Windows 10/11
- PowerShell 7.0 or later
- Windows Package Manager (winget) installed
- Administrator privileges

## Installation

### Option 1: Clone the repository

```powershell
# Clone the repository
git clone https://github.com/yourusername/winget-upgrade-helper.git
cd winget-upgrade-helper
```

### Option 2: Direct download

1. Download the latest release from the [releases page](https://github.com/yourusername/winget-upgrade-helper/releases)
2. Extract the ZIP file
3. Open a PowerShell terminal as Administrator
4. Navigate to the extracted directory

## Usage

### Basic usage

```powershell
# List all available updates
.\winget-upgrade-helper.ps1

# List updates from winget source only
.\winget-upgrade-helper.ps1 -Source Winget

# Install all available updates (with confirmation)
.\winget-upgrade-helper.ps1 -InstallAll

# Install specific updates by ID or name (supports wildcards)
.\winget-upgrade-helper.ps1 -Install "*Visual Studio*", "*Git*"

# Skip confirmation prompts
.\winget-upgrade-helper.ps1 -InstallAll -Force

# Preview what would be installed
.\winget-upgrade-helper.ps1 -InstallAll -WhatIf
```

### Command-line parameters

| Parameter | Description | Example |
|-----------|-------------|---------|
| `-List` | List available updates (default) | `-List` |
| `-InstallAll` | Install all available updates | `-InstallAll` |
| `-Install` | Install specific updates by ID/name | `-Install "*Visual Studio*", "Git"` |
| `-Source` | Filter updates by source | `-Source Winget` |
| `-Force` | Skip confirmation prompts | `-Force` |
| `-WhatIf` | Show what would happen | `-WhatIf` |
| `-LogFile` | Specify custom log file | `-LogFile "C:\logs\updates.log"` |

### Examples

```powershell
# List updates from Microsoft Store only
.\winget-upgrade-helper.ps1 -Source MSStore

# Install all updates without confirmation
.\winget-upgrade-helper.ps1 -InstallAll -Force

# Install specific updates with wildcards
.\winget-upgrade-helper.ps1 -Install "*Python*", "*Node*"

# Preview what would be installed from winget
.\winget-upgrade-helper.ps1 -Source Winget -WhatIf
```

## Contributing

Contributions are welcome! Please read the [contributing guidelines](CONTRIBUTING.md) before submitting a pull request.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for a list of changes in each version.
