# Contributing to Winget Upgrade Helper

Thank you for your interest in contributing to Winget Upgrade Helper! We appreciate your time and effort in helping to improve this project.

## How to Contribute

### Reporting Issues

If you find a bug or have a feature request, please open an issue on GitHub. When reporting a bug, please include:

- A clear description of the issue
- Steps to reproduce the problem
- Expected behavior
- Actual behavior
- Screenshots if applicable
- Your environment (Windows version, PowerShell version, winget version)

### Making Changes

1. Fork the repository and create a new branch for your changes:

   ```bash
   git checkout -b feature/your-feature-name
   ```

2. Make your changes following the project's coding standards:
   - Use consistent indentation (spaces, 4 spaces per level)
   - Write clear, concise commit messages
   - Document new features and update documentation

3. Test your changes thoroughly:
   - Run the test scripts
   - Test on different Windows versions if possible
   - Verify backward compatibility

4. Submit a pull request with a clear description of your changes:
   - Reference any related issues
   - Explain the purpose of the changes
   - Include any relevant test results

## Development Setup

### Prerequisites

- Windows 10/11
- PowerShell 7.0 or later
- Git
- Windows Package Manager (winget)

### Getting Started

1. Clone the repository:

   ```bash
   git clone https://github.com/yourusername/winget-upgrade-helper.git
   cd winget-upgrade-helper
   ```

2. Create a new branch for your changes:

   ```bash
   git checkout -b feature/your-feature-name
   ```

3. Make your changes and test them:

   ```powershell
   .\test_script.ps1
   .\test_parameters.ps1
   ```

4. Run the linter to check for issues:

   ```powershell
   Invoke-ScriptAnalyzer -Path .\winget-upgrade-helper.ps1 -Severity @('Error', 'Warning')
   ```

## Code Style

- Use PascalCase for function names
- Use camelCase for variable names
- Use descriptive variable and function names
- Add comments to explain complex logic
- Follow the existing code style for consistency

## Testing

Please ensure your changes are thoroughly tested. The project includes test scripts that should be run before submitting a pull request:

- `test_script.ps1` - Basic functionality tests
- `test_parameters.ps1` - Command-line parameter tests

## Pull Request Process

1. Ensure any install or build dependencies are removed before the end of the layer when doing a build.
2. Update the README.md and CHANGELOG.md with details of changes.
3. Increase the version number in VERSION and winget-upgrade-helper.ps1 to the new version that this Pull Request would represent.
4. The project maintainers will review your pull request and provide feedback.
5. Once the pull request is approved, it will be merged into the main branch.

## Code of Conduct

This project adheres to the [Contributor Covenant Code of Conduct](CODE_OF_CONDUCT.md). By participating, you are expected to uphold this code.

## License

By contributing, you agree that your contributions will be licensed under the MIT License.
