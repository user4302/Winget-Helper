# Release Process

This document outlines the steps to create a new release of the Winget Upgrade Helper.

## Pre-release Checklist

1. Ensure all changes are committed and pushed to the `main` branch
2. Verify that all tests are passing
3. Update the `CHANGELOG.md` with the new version and changes
4. Update the version number in the `VERSION` file

## Creating a Release

### Automatic Release (Recommended)

1. Update the `VERSION` file with the new version number (e.g., `0.2.0`)
2. Commit the change with a message like `chore: Bump version to 0.2.0`
3. Push the changes to the `main` branch
4. Go to CI/CD > Pipelines in GitLab
5. Run the `create_release` job manually
6. The pipeline will:
   - Create a new Git tag (e.g., `v0.2.0`)
   - Create a new release in GitLab
   - Include the changelog section in the release notes

### Manual Release

If you need to create a release manually:

```bash
# 1. Update version in VERSION file
echo "0.2.0" > VERSION

# 2. Commit the change
git add VERSION
git commit -m "chore: Bump version to 0.2.0"

# 3. Create and push tag
git tag -a v0.2.0 -m "Version 0.2.0"
git push origin v0.2.0

# 4. Create release in GitLab web interface
#    - Go to Repository > Releases > New release
#    - Select the new tag (v0.2.0)
#    - Copy the relevant section from CHANGELOG.md
#    - Click "Create release"
```

## Post-release Tasks

1. Update the `UNRELEASED` section in `CHANGELOG.md` for the next version
2. Consider creating a new branch for the next development cycle

## Troubleshooting

- If the release fails, check the pipeline logs in GitLab
- Ensure the `GITLAB_ACCESS_TOKEN` CI/CD variable is set with `api` scope
- Verify that the version in `VERSION` follows semantic versioning (e.g., `MAJOR.MINOR.PATCH`)
