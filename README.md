# Winget Upgrade Helper

[![Version](https://img.shields.io/badge/version-0.2.0-blue.svg)](CHANGELOG.md)

A powerful PowerShell script to help manage Windows package updates using winget with an intuitive interface and advanced features.

## Features

- ✅ Check for available updates across all sources
- 📋 List updates in a clean, readable table format
- 🔍 Filter updates by source (winget, Microsoft Store, etc.)
- ⚡ Install all updates or specific updates
- 🎯 Interactive mode for selecting updates to install
- 📊 Detailed update summary and statistics
- 💾 Export/Import update lists via CSV files
- 🔄 Batch process multiple package installations
- 🔍 Search and download packages directly
- 📁 Organized package storage with automatic directory structure
- 🛡️ Safety features like `-WhatIf` and `-Force` parameters
- 📝 Comprehensive logging and error handling
- 🚀 Improved winget command execution and output parsing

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

### Quick Start

1. Download the latest release or clone the repository
2. Run the script by double-clicking `winget-upgrade-helper.ps1` or from PowerShell:
   ```powershell
   .\winget-upgrade-helper.ps1
   ```
3. Follow the on-screen menu to manage your updates

### Package Management Workflow

1. **Check for updates** (Option 1)
2. **Export updates** to CSV (Option 6) for review
3. **Download packages** (Option 7) using the exported CSV
4. **Install packages** (Option 8) from the downloaded files

### Directory Structure

Packages are organized in the following structure:
```
winget/
  ├── Package.Id.1/
  │   └── installer.exe
  └── Package.Id.2/
      └── installer.msi
```

### Menu Options

1. **List available updates**: Shows all available updates
2. **Install specific updates**: Select which updates to install from a list
3. **Install all updates**: Installs all available updates (requires admin)
4. **Check winget version**: Displays the installed winget version
5. **Search and download package**: Search for and download packages
6. **Export updates to CSV**: Save update list to a CSV file
7. **Download using CSV**: Download packages listed in a CSV file
8. **Import and install from CSV**: Install packages from a previously saved CSV
9. **View logs**: View application logs
0. **Quit**: Exits the program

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
- Internet connection (for downloading packages and updates)

## Troubleshooting

### Common Issues

#### Execution Policy Error
If you get an error about execution policy, run:
```powershell
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
```

#### Missing Installers
- Ensure packages are downloaded to the correct directory
- Check that the package ID matches the directory name
- Verify you have sufficient permissions to access the download directory

#### Installation Failures
- Run the script as Administrator
- Check the logs for detailed error information
- Ensure you have enough disk space for installations

### Viewing Logs
Use Option 9 from the main menu to view detailed logs of all operations.

## Contributing

Contributions are welcome! Please read the [contributing guidelines](CONTRIBUTING.md) before submitting a pull request.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for a list of changes in each version.
