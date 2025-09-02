# Usage Examples

This document provides practical examples and scenarios for using the Claude Code Extension Patcher.

## Quick Start Examples

### 1. Basic Permission Bypass
Most common use case - skip file permission prompts:

```bash
./patch-claude-extension.sh
```

This adds `--dangerously-skip-permissions` to Claude Code launches.

### 2. Debug Mode
Enable debug logging for troubleshooting:

```bash
./patch-claude-extension-advanced.sh --arg "--debug"
```

### 3. Multiple Flags
Combine multiple arguments:

```bash
./patch-claude-extension-advanced.sh --arg "--dangerously-skip-permissions --debug --verbose"
```

### 4. Auto-Install
Patch and automatically install without prompting:

```bash
./patch-claude-extension-advanced.sh --arg "--debug" --install
```

## Development Workflow Examples

### Scenario 1: Local Development
Working on personal projects where file permissions are too restrictive:

```bash
# Skip permissions and enable verbose logging
./patch-claude-extension-advanced.sh --arg "--dangerously-skip-permissions --verbose"
```

### Scenario 2: Debugging Issues
Troubleshooting Claude Code behavior:

```bash
# Enable all debugging options
./patch-claude-extension-advanced.sh --arg "--debug --verbose --log-level trace"
```

### Scenario 3: Corporate Environment
Working in environments with strict file permissions:

```bash
# Basic permission bypass (most common)
./patch-claude-extension.sh
```

### Scenario 4: Testing New Flags
Experimenting with new Claude Code command-line options:

```bash
# Add experimental flags (replace with actual flags as they become available)
./patch-claude-extension-advanced.sh --arg "--experimental-feature --max-tokens 8000"
```

## Advanced Configuration Examples

### Custom Arguments Based on Environment

Create environment-specific scripts:

**development.sh:**
```bash
#!/bin/bash
./patch-claude-extension-advanced.sh --arg "--dangerously-skip-permissions --debug --verbose" --install
```

**production.sh:**
```bash
#!/bin/bash
./patch-claude-extension-advanced.sh --arg "--verbose" --install
```

### Automated Updates

Script to automatically update and patch when new extension versions are released:

**auto-update.sh:**
```bash
#!/bin/bash
set -e

echo "🔄 Updating Claude Code Extension..."

# Uninstall current version
code --uninstall-extension anthropic.claude-code || true

# Patch with desired arguments
./patch-claude-extension-advanced.sh --arg "--dangerously-skip-permissions --debug" --install

echo "✅ Update complete!"
```

## Troubleshooting Examples

### Problem: Extension Won't Install
```bash
# First, uninstall the official version
code --uninstall-extension anthropic.claude-code

# Then install patched version
./patch-claude-extension.sh
```

### Problem: Patch Verification Failed
The extension might have been updated. Check for script updates:

```bash
# Download fresh copy and try again
./download-extension.sh --extract
./patch-claude-extension.sh
```

### Problem: VS Code Doesn't Recognize Extension
```bash
# Force reinstall
code --uninstall-extension anthropic.claude-code
./patch-claude-extension.sh
# Restart VS Code
```

## Testing Your Patches

### Verify the Patch Worked

1. Install the patched extension
2. Open a project in VS Code
3. Use `Cmd+Escape` (or `Ctrl+Escape`) to launch Claude Code
4. Check the terminal command - you should see your arguments

### Check Extension Output

1. Open VS Code Developer Tools (`Help` > `Toggle Developer Tools`)
2. Look for extension logs mentioning your arguments
3. Check the terminal output for the actual command executed

## Integration Examples

### With Shell Scripts

**patch-and-test.sh:**
```bash
#!/bin/bash
set -e

# Patch with debug flags
./patch-claude-extension-advanced.sh --arg "--debug --verbose" --install

# Test by launching VS Code
code .

echo "✅ Extension patched and VS Code launched"
echo "Use Cmd+Escape to test Claude Code with debug flags"
```

### With Development Environment Setup

Add to your development setup scripts:

**setup-dev-env.sh:**
```bash
#!/bin/bash

# Install development tools
brew install node

# Setup Claude Code with permissions bypass
cd ~/tools/claude-code-patcher
./patch-claude-extension.sh

echo "Development environment ready!"
```

## Common Argument Combinations

### For Security-Conscious Users
```bash
# Skip permissions but keep other security measures
./patch-claude-extension-advanced.sh --arg "--dangerously-skip-permissions"
```

### For Debugging
```bash
# Full debugging information
./patch-claude-extension-advanced.sh --arg "--debug --verbose --log-level debug"
```

### For Performance Testing
```bash
# Add performance monitoring (example - adjust based on actual Claude Code flags)
./patch-claude-extension-advanced.sh --arg "--verbose --profile"
```

### For Different Log Levels
```bash
# Minimal logging
./patch-claude-extension-advanced.sh --arg "--log-level error"

# Verbose logging
./patch-claude-extension-advanced.sh --arg "--log-level debug"

# Maximum logging
./patch-claude-extension-advanced.sh --arg "--log-level trace --verbose"
```

## Best Practices

### 1. Version Management
Always use version-bumped extensions to avoid conflicts:
- The scripts automatically increment version numbers
- This prevents VS Code update conflicts

### 2. Backup Strategy
Keep backups of working configurations:
```bash
# After successful patch, backup the .vsix
cp claude-code-patched-*.vsix ~/backups/
```

### 3. Testing Process
Always test patches in a separate VS Code instance first:
```bash
# Use different profile for testing
code --user-data-dir /tmp/vscode-test
```

### 4. Documentation
Document your arguments for team members:
```bash
# Create a team-specific script
cat > team-patch.sh << 'EOF'
#!/bin/bash
# Team Claude Code Configuration
# Adds debug mode and permission bypass for development
./patch-claude-extension-advanced.sh --arg "--dangerously-skip-permissions --debug" --install
EOF
```

---

## Need Help?

- Check the main [README.md](../README.md) for troubleshooting
- Examine the generated `.vsix` files to understand changes
- Test with `--help` flags on all scripts
- Use `--keep-temp` flag to examine intermediate files