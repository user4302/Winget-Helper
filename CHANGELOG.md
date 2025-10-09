# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Added one-line installer script (`install.ps1`)
- Added `wuh.cmd` wrapper for easier command-line access
- Added support for environment variable configuration
- Added command-line argument support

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
