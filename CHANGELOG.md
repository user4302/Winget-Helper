# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- New `run.ps1` launcher for better execution policy handling
- Automatic execution policy bypass for seamless script execution
- Improved error handling and user feedback during script execution
- New 'Search and install package' feature (option 9 in Management section)
- Interactive package search and installation functionality
- Separate ID column in package selection grids for better readability
- CLI-based confirmation for package installation

### Changed

- Updated `wuh.cmd` to use the new `run.ps1` launcher
- Modified installation process to include the launcher
- Enhanced PATH management in install/uninstall scripts
- Improved error handling and user feedback
- Reorganized menu structure for better logical grouping
- Updated main script to handle new menu options (now 11 total options)
- Standardized package display format across search/download and search/install functions
- Replaced ConsoleGuiTools with default CLI for package installation confirmation
- Improved CLI confirmation display with clear package details

## [0.5.3] - 2024-01-16

### Added
- Comprehensive documentation update with proper GitLab URLs
- Enhanced README with structured sections and badges
- New SECURITY.md file for vulnerability reporting
- Updated CONTRIBUTING.md with GitLab-specific guidelines
- MIT LICENSE file added

### Changed
- Updated version references throughout documentation
- Improved project structure documentation
- Enhanced installation and usage instructions
- Better organization of features and technical stack information

### Fixed
- Corrected GitLab repository URLs in all documentation
- Updated version badge to reflect current version 0.5.3

## [0.5.1] - Previous Release

### Added
- Improved package installation confirmation
- Enhanced CLI experience
- Better package management workflow

### Changed
- Updated installation process
- Improved user interface
- Enhanced error handling

## [0.5.0] - 2025-10-10

### Added

- Modular codebase structure with dedicated function folders
- New installation system that preserves directory structure
- Enhanced error handling and logging during installation
- Support for future module expansion

### Changed

- Restructured project layout for better maintainability
- Updated installation process to handle module-based structure
- Improved script initialization and function loading
- More robust error handling during script startup

### Fixed
- Fixed issues with function loading order
- Resolved path resolution problems in installation
- Improved compatibility with different system configurations
- Fixed package search result parsing to handle names with spaces
- Corrected field mapping in package selection
- Improved reliability of package search in both GUI and console modes

## [0.4.0] - 2025-10-10

### Added
- Offline package installation from CSV
- Support for multiple installer types:
  - MSI packages with silent installation
  - EXE installers with automatic silent switch detection
  - NSIS (Nullsoft) installers
  - Inno Setup installers
  - MSIX/APPX packages
  - ZIP file extraction
- Automatic installer type detection
- Admin rights verification for system-level installations
- Improved CSV handling with better path resolution
- Package installation preview
- Detailed installation progress reporting
- Support for winget export format
- Automatic handling of duplicate packages
- Better error handling for failed installations

### Changed
- Completely redesigned installer engine
- Improved silent installation parameters
- Enhanced error messages and debugging information
- Better handling of different package formats
- Optimized package directory structure
- Improved user feedback during installation
- More robust path handling
- Streamlined package processing

### Fixed
- Fixed issues with silent installation
- Resolved path resolution problems
- Fixed package detection in subdirectories
- Improved error handling for missing files
- Fixed issues with special characters in paths
- Resolved problems with admin elevation
- Fixed package version comparison
- Improved handling of failed installations

## [0.3.0] - 2025-10-10

### Added
- Comprehensive logging system with file and console output
- Log rotation with 30-day retention
- CSV import/export functionality
- Offline installer download support
- Batch processing capability
- Admin privilege checking and elevation
- Progress indicators for long-running operations
- Color-coded console output
- Interactive and non-interactive modes
- Paged output for long lists
- Input validation and sanitization
- Function documentation
- View logs directly from the application

### Changed
- Completely restructured script with modular function-based design
- Improved menu system with clear sections
- Enhanced error messages and status updates
- Better package selection logic
- Improved path handling for different environments
- Consistent naming conventions
- Removed duplicate code
- Improved performance for large package lists

### Fixed
- Fixed string comparison issues
- Fixed log file viewing functionality
- Fixed package selection logic
- Improved error handling for missing dependencies
- Fixed various edge cases in package management

## [0.2.0] - 2023-11-15

### Added
- One-line installer script (`install.ps1`)
- `uninstall.ps1` script for clean removal
- `wuh.cmd` wrapper for easier command-line access
- Support for environment variable configuration
- Command-line argument support
- Automatic execution policy bypass in install script

### Changed
- Removed administrator requirements for installation
- Changed installation directory to `%LOCALAPPDATA%\winget-upgrade-helper`

## [0.2.0] - 2025-10-09

### Added

- Added CSV export functionality for update lists (option 6)
- Added CSV-based download functionality (option 7)
- Added CSV import and install functionality (option 8)
- Added support for silent MSI installations
- Added progress feedback during export/import operations
- Added installer detection for different package types (exe, msi, msix, appxbundle)
- Added batch processing for multiple package installations
- Added success/failure counters for installations
- Added package search and download functionality (option 5)
- Added interactive package selection table
- Added support for package search using winget

### Changed

- Improved installer search to look in package ID-named subdirectories
- Enhanced error handling for file operations
- Improved file path handling for cross-platform compatibility
- Updated README with new features and usage instructions
- Streamlined the installation process
- Improved user feedback and progress reporting

### Fixed

- Fixed syntax errors in try-catch blocks
- Fixed installer path resolution for different package types
- Improved error handling for missing files or directories
- Fixed package selection and installation flow
- Fixed markdown formatting in README and CHANGELOG

## [0.1.1] - 2025-08-29

### Fixed

- Fixed syntax error in try-catch block in Get-AvailableUpdates function
- Improved error handling for winget output parsing
- Fixed issue with package selection interface showing headers as selectable items
- Resolved issues with winget command execution and output handling

### Changed

- Updated package installation logic to be more robust
- Improved error messages and user feedback
- Enhanced output formatting for better readability
- Better handling of winget command execution

### Added

- Support for handling different winget output formats
- Better detection of available updates
- More detailed error reporting for troubleshooting
- Added test-winget.ps1 for testing winget functionality
- Improved documentation and error messages
- Enhanced output formatting with aligned columns
- Added update summary information
- Added comprehensive command-line parameters
- Added support for filtering updates by source
- Added -WhatIf support for dry runs
- Added -Force parameter to skip confirmations
- Added detailed help documentation
- Added CONTRIBUTING.md with contribution guidelines
- Added CODE_OF_CONDUCT.md for community standards
- Added test_parameters.ps1 for parameter testing
- Enhanced README with comprehensive usage examples

### Changed

- Improved winget output parsing to handle fixed-width columns
- Enhanced error messages and user feedback
- Better handling of winget command output
- Restructured script to support multiple parameter sets
- Improved script documentation with examples
- Updated project documentation for contributors
