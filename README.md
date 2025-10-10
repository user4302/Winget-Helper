# Winget Upgrade Helper

[![Version](https://img.shields.io/badge/version-0.5.1-blue.svg)](CHANGELOG.md)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

A powerful PowerShell module to help manage Windows package updates using winget with an intuitive interface and advanced features. This tool simplifies package management with a modular architecture, user-friendly menu system, batch operations, and comprehensive logging.

> **Note:** Version 0.5.1 introduces improved package installation confirmation and CLI experience. Please uninstall any previous versions before upgrading.

## ✨ Features

### Core Functionality
- ✅ Check for available updates across all sources
- 📋 List updates in a clean, readable table format
- ⚡ Install updates individually or in batches
- 🔍 Search and install packages directly from the repository with clear CLI confirmation
- 💾 Export/import update lists via CSV
- 📥 Download and install offline packages

### Package Installation
- 🛠️ Supports multiple installer types:
  - MSI packages with silent installation
  - EXE installers with automatic silent switch detection
  - NSIS (Nullsoft) installers
  - Inno Setup installers
  - MSIX/APPX packages
  - ZIP file extraction
- 🔄 Automatic installer type detection
- 🔒 Admin rights verification for system-level installations
- 📦 Batch processing of multiple packages

### Enhanced Experience
- 🎨 Color-coded console output with improved readability
- 📊 Progress indicators for long operations
- 🔍 Search and filter packages
- 📝 Comprehensive logging system
- 🔄 Automatic log rotation (30-day retention)
- 🔒 Admin privilege detection and handling
- 📋 Package installation preview
- 📊 Detailed installation progress reporting

### Advanced Features
- 🖥️ Both interactive and non-interactive modes
- 📁 Customizable download and installation directories
- 📋 CSV import/export for batch operations
- 🔍 Detailed package information and version comparison
- 🎯 Interactive mode for selecting updates to install
- 📊 Version comparison and management
- 🛡️ Safety features like `-WhatIf` and `-Force` parameters
- 📝 Comprehensive error handling and recovery
- 🚀 Optimized performance for large package lists

## 🚀 Getting Started

### Installation

```powershell
# Run the installer script
.\install.ps1
```

This will:
1. Create a directory in `%LOCALAPPDATA%\winget-upgrade-helper`
2. Download all necessary files
3. Add the directory to your PATH
4. Create a `wuh` command for easy access

### Usage

```powershell
# Start the interactive menu
wuh

# Or run specific commands
wuh list
wuh install <package>
wuh update
```

### Prerequisites

- Windows 10/11
- PowerShell 7.0 or later
- Windows Package Manager (winget) installed

## 🚀 Installation

### One-Line Install (Recommended)

Open a PowerShell terminal and run:

```powershell
# Install or update wuh
irm https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper/-/raw/main/install.ps1 | iex
```

This will:

- Automatically bypass execution policy for the installation
- Create `%LOCALAPPDATA%\winget-upgrade-helper\` if it doesn't exist
- Download the latest `wuh.ps1`
- Create a `wuh.cmd` wrapper
- Add the directory to your PATH

### Uninstalling

To remove wuh and clean up:

```powershell
irm https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper/-/raw/main/uninstall.ps1 | iex
```

Or if you have the script locally:

```powershell
.\uninstall.ps1
```

### Manual Installation

1. Download the latest `wuh.ps1` from the [releases page](https://gitlab.com/your-username/winget-upgrade-helper/-/releases)
2. Place it in a directory in your system PATH
3. (Optional) Create a `wuh.cmd` file in the same directory with:
   ```cmd
   @echo off
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0wuh.ps1" %*
   ```

## 💻 Usage

### Quick Start

After installation, simply open any terminal and type:

```bash
wuh
```

### Running as Administrator

For installation tasks, run as Administrator:

```bash
# Windows Terminal
wuh

# Or if you need to elevate:
Start-Process wt -Verb RunAs -ArgumentList "wuh"
```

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

## 🎯 Features

### Core Functionality

- 🔍 **Check for updates** - Scan all winget sources for available updates
- 📦 **Batch operations** - Install, update, or remove multiple packages at once
- 💾 **Export/Import** - Save and load package lists as CSV files
- 📂 **Organized storage** - Automatic directory structure for downloaded packages

### Menu Options

1. **List available updates** - Shows all available updates
2. **Install specific updates** - Select which updates to install from a list
3. **Install all updates** - Installs all available updates (requires admin)
4. **Check winget version** - Displays the installed winget version
5. **Search and download package** - Search for and download packages
6. **Export updates to CSV** - Save update list to a CSV file
7. **Download using CSV** - Download packages listed in a CSV file
8. **Import and install from CSV** - Install packages from a saved CSV
9. **View logs** - View application logs
0. **Quit** - Exits the program

### Interactive Package Selection

When you choose option 2 (Install specific updates), you'll see an interactive interface where you can:

- Use the **Up/Down arrow keys** to navigate the list
- Press **Space** to select/deselect a package
- Press **Enter** to confirm your selection and proceed with installation
Selected packages will be marked with `[X]` and the current selection will be indicated with `->`.

After confirming your selection, you'll see a summary of the packages to be installed and be asked to confirm before proceeding.

### System Requirements

- Windows 10/11
- PowerShell 5.1+ (7.0+ recommended)
- Windows Package Manager (winget) - [Installation Guide](https://docs.microsoft.com/en-us/windows/package-manager/winget/)
- Administrator rights (required for installations)
- Internet connection (for package downloads and updates)

### First-Time Setup

1. Ensure winget is installed (comes with Windows 11 by default)
2. Open a new terminal and run:
   ```bash
   winget --version
   ```
3. If not found, install winget from the [Microsoft Store](https://apps.microsoft.com/store/detail/app-installer/9NBLGGH4NNS1)

## 🛠️ Advanced Usage

### Command Line Arguments

```bash
# Run with logging enabled
wuh -LogLevel Debug

# Force update checks (ignore cache)
wuh -Force

# Specify a custom download directory
wuh -DownloadPath "D:\Downloads\winget-packages"
```

### Environment Variables

- `WUH_DEBUG` - Enable debug logging when set to `1`
- `WUH_CACHE_DIR` - Custom cache directory path
- `WUH_DOWNLOAD_DIR` - Custom download directory

## 🐛 Troubleshooting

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
