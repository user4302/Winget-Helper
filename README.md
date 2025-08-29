# Winget Upgrade Helper

[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)](CHANGELOG.md)

The Winget Upgrade Helper is a PowerShell script designed to simplify the process of managing software updates using the Windows Package Manager (winget). This script allows you to list available updates, download offline installers, install updates, and export or import update lists.

> **Note**: This is a fresh start of the project. Development is in progress.

## Features

- **List Available Updates**: Check for software updates available through winget.
- **Download Offline Installers**: Download installers for updates to a specified directory.
- **Install Updates**: Install updates directly from the list of available updates.
- **Export Update List**: Save the list of available updates to a file for later use.
- **Import Update List**: Load a list of updates from a file and perform actions on them.

## Prerequisites

- Windows 10 or later
- Windows Package Manager (winget) installed
- PowerShell 7 or later

## Installation

1. Clone the repository or download the script file `winget_upgrade_helper.ps1`.
2. Ensure that winget is installed and configured on your system.

## Usage

1. **Run via PowerShell**:
   - Open PowerShell with administrative privileges.
   - Navigate to the directory containing `winget_upgrade_helper.ps1`.
   - Run the script using the command:

     ```powershell
     .\winget_upgrade_helper.ps1
     ```

2. **Run by Double-Clicking**:
   - Navigate to the directory containing `winget_upgrade_helper.ps1`.
   - Double-click the `winget_upgrade_helper.ps1` file to execute it.

3. Follow the on-screen menu to choose your desired action:
   - **1**: Show available updates
   - **2**: Import updates from file
   - **0**: Exit

## Menu Options

- **Show Available Updates**: Lists all updates available through winget.
- **Download Offline Installers**: Downloads the installers for selected updates to a specified directory.
- **Install Updates**: Installs the selected updates directly.
- **Export Updates to File**: Saves the list of available updates to a `.wuh` file.
- **Import Updates from File**: Loads updates from a `.wuh` file and allows you to download or install them.

## Notes

- Ensure that you have the necessary permissions to run scripts and install software on your system.
- The script checks for existing installer files and skips downloading if they are already present.

## License

This project is licensed under the MIT License. See the [LICENSE](LICENSE) file for more details.

## Contributing

Contributions are welcome! Please fork the repository and submit a pull request with your changes.

## Contact

For questions or feedback, please contact me via GitLab. You can use the issues tab or other available methods within GitLab to reach out.
