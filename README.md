# Winget Upgrade Helper 🚀

[![Version](https://img.shields.io/badge/version-0.5.3-blue.svg)](CHANGELOG.md)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![PowerShell](https://img.shields.io/badge/PowerShell-7.0+-blue.svg)](https://docs.microsoft.com/en-us/powershell/)

A powerful PowerShell module that simplifies Windows package management using winget with an intuitive interface and advanced features. This tool streamlines software updates with a modular architecture, user-friendly menu system, batch operations, and comprehensive logging.

## Features ✨

- 🔍 **Check for updates** - Scan all winget sources for available updates
- 📦 **Batch operations** - Install, update, or remove multiple packages at once
- 💾 **Export/Import** - Save and load package lists as CSV files for offline management
- 🛠️ **Multi-installer support** - Handles MSI, EXE, NSIS, Inno Setup, MSIX/APPX, and ZIP packages
- 🎨 **Interactive interface** - User-friendly menu system with color-coded output
- 📊 **Progress tracking** - Visual indicators and detailed installation reporting
- 🔍 **Package search** - Search and install packages directly from the repository
- 📝 **Comprehensive logging** - Automatic log rotation with 30-day retention
- 🖥️ **Admin handling** - Automatic privilege detection and elevation prompts

## Tech Stack / Built With 🛠️

- ![PowerShell](https://img.shields.io/badge/PowerShell-7.0+-5391FE?logo=powershell) PowerShell 7.0+
- ![Windows](https://img.shields.io/badge/Windows-10/11-0078D4?logo=windows) Windows Package Manager (winget)
- ![Git](https://img.shields.io/badge/GLab-FC6D26?logo=gitlab) Version Control

## Prerequisites

- Windows 10/11
- PowerShell 7.0 or later
- Windows Package Manager (winget) installed
- Administrator rights (required for installations)
- Internet connection (for package downloads and updates)

## Installation 📥

### One-Line Install (Recommended)

```powershell
irm https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper/-/raw/main/install.ps1 | iex
```

### Manual Installation

```bash
# Clone the repository
git clone https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper.git
cd winget-upgrade-helper

# Run the installer
.\install.ps1
```

This will create a `wuh` command that you can use from any terminal.

## Usage / Quick Start ⚡

```bash
# Start the interactive menu
wuh

# Run specific commands
wuh list
wuh install <package>
wuh update
```

### Main Menu Options

1. **List available updates** - Shows all available updates
2. **Install specific updates** - Select which updates to install
3. **Install all updates** - Installs all available updates (requires admin)
4. **Check winget version** - Displays the installed winget version
5. **Search and download package** - Search for and download packages
6. **Export updates to CSV** - Save update list to a CSV file
7. **Download using CSV** - Download packages listed in a CSV file
8. **Import and install from CSV** - Install packages from a saved CSV
9. **View logs** - View application logs
0. **Quit** - Exits the program

## Project Structure 📂

```
winget-upgrade-helper/
├── app/
│   ├── Functions/
│   │   ├── Helpers/          # Utility functions
│   │   ├── Logging/          # Logging functionality
│   │   ├── Menu/             # Menu system functions
│   │   └── PackageManagement/ # Core package operations
│   ├── logs/                 # Application logs
│   └── main.ps1             # Main application script
├── install.ps1               # Installation script
├── run.ps1                   # PowerShell 7 launcher
├── uninstall.ps1             # Uninstallation script
├── VERSION                   # Current version
└── README.md                 # This file
```

## Configuration 🔧

### Environment Variables

- `WUH_DEBUG` - Enable debug logging when set to `1`
- `WUH_CACHE_DIR` - Custom cache directory path
- `WUH_DOWNLOAD_DIR` - Custom download directory

### Command Line Arguments

```bash
# Run with logging enabled
wuh -LogLevel Debug

# Force update checks (ignore cache)
wuh -Force

# Specify a custom download directory
wuh -DownloadPath "D:\Downloads\winget-packages"
```

## Development / Running Locally 🏗️

```bash
# Clone the repository
git clone https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper.git
cd winget-upgrade-helper

# Run the main script directly
.\app\main.ps1

# Or use the launcher
.\run.ps1
```

## Testing 🧪

The project includes comprehensive error handling and logging. Test your changes by:

1. Running the main script with different scenarios
2. Checking the logs in `app/logs/` directory
3. Testing with various package types and installer formats

## Building for Production 🏭

The project is ready for production use. To create a release:

1. Update the version in the `VERSION` file
2. Update `CHANGELOG.md` with new features
3. Test the installation and uninstallation scripts
4. Commit and tag the release

## Deployment 🚀

The tool is deployed via the installation script which:
- Creates a directory in `%LOCALAPPDATA%\winget-upgrade-helper`
- Downloads all necessary files
- Adds the directory to your PATH
- Creates a `wuh` command for easy access

## Contributing 🤝

We welcome contributions! Please read our [Contributing Guidelines](CONTRIBUTING.md) before submitting a pull request.

For any questions, bug reports, feature requests, or security concerns, please open an issue on GitLab: https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper/-/issues

## License 📄

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Support & Contact 👋

For any questions, bug reports, feature requests, or security concerns, please open an issue on GitLab: https://gitlab.com/user4302_Projects/coding/powershell/winget-upgrade-helper/-/issues. No email or direct messaging support is available.

## Acknowledgments 🙏

- Thanks to the Windows Package Manager team for creating winget
- Appreciation to the PowerShell community for inspiration and best practices
- Gratitude to all contributors who help improve this project
