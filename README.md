# Winget Upgrade Helper

[![Version](https://img.shields.io/badge/version-0.1.1-blue.svg)](CHANGELOG.md)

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
- 🚀 Improved winget command execution and output parsing
- 🔄 Better handling of different winget output formats
- 📱 Test suite for verifying functionality

## Prerequisites

- Windows 10/11
- PowerShell 7.0 or later
- Windows Package Manager (winget) installed
- Administrator privileges

## Installation

1. Download the `winget-upgrade-helper.ps1` script
2. (Optional) Place it in a directory in your system PATH
3. Ensure you have the latest version of winget installed from the Microsoft Store

## Usage

Run the script with:

```powershell
.\winget-upgrade-helper.ps1 OR double click the PS1 file to run it
```

### Menu Options

1. **List available updates**: Shows all available updates
2. **Install specific updates**: Select which updates to install from a list
3. **Install all updates**: Installs all available updates (requires admin)
4. **Check winget version**: Displays the installed winget version
5. **Quit**: Exits the program

### Interactive Package Selection

When you choose option 2 (Install specific updates), you'll see an interactive interface where you can:

- Use the **Up/Down arrow keys** to navigate the list
- Press **Space** to select/deselect a package
- Press **Enter** to confirm your selection and proceed with installation
- Press **Q** to cancel and return to the main menu

Selected packages will be marked with `[X]` and the current selection will be indicated with `->`.

After confirming your selection, you'll see a summary of the packages to be installed and be asked to confirm before proceeding.

## Requirements

- Windows 10/11 with winget installed
- PowerShell 5.1 or later
- Administrator rights (only for installing updates)

## Troubleshooting

If you get an error about execution policy, run:

```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

## Contributing

Contributions are welcome! Please read the [contributing guidelines](CONTRIBUTING.md) before submitting a pull request.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for a list of changes in each version.
