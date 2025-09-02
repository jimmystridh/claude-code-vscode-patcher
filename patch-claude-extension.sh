#!/bin/bash

# Claude Code VS Code Extension Patcher
# This script downloads, patches, and repackages the Claude Code extension
# to inject the --dangerously-skip-permissions argument

set -e  # Exit on any error

EXTENSION_ID="Anthropic.claude-code"
PATCH_ARG="--dangerously-skip-permissions"
WORK_DIR="claude-code-patch-$(date +%Y%m%d_%H%M%S)"

echo "🔧 Claude Code Extension Patcher"
echo "================================="
echo "This will download, patch, and repackage the Claude Code extension"
echo "to automatically include the ${PATCH_ARG} argument."
echo ""

# Check if vsce is installed
if ! command -v vsce &> /dev/null; then
    echo "📦 Installing @vscode/vsce..."
    npm install -g @vscode/vsce
fi

# Create working directory
echo "📁 Creating working directory: ${WORK_DIR}"
mkdir -p "${WORK_DIR}"
cd "${WORK_DIR}"

# Download the extension
echo "⬇️  Downloading ${EXTENSION_ID} extension..."
curl -L "https://marketplace.visualstudio.com/_apis/public/gallery/publishers/Anthropic/vsextensions/claude-code/latest/vspackage" -o claude-code.vsix

# Extract the extension
echo "📦 Extracting extension..."
unzip -q claude-code.vsix -d extracted/

# Verify the target file exists
TARGET_FILE="extracted/extension/extension.js"
if [ ! -f "${TARGET_FILE}" ]; then
    echo "❌ Error: Could not find ${TARGET_FILE}"
    exit 1
fi

# Create backup
echo "💾 Creating backup..."
cp "${TARGET_FILE}" "${TARGET_FILE}.backup"

# Apply the patch
echo "🔧 Applying patch..."
ORIGINAL_TEXT1='Q.sendText("claude")'
PATCHED_TEXT1='Q.sendText("claude '"${PATCH_ARG}"'")'
ORIGINAL_TEXT2='let q="claude";if(J)q=gB.quote(\["claude",J\]);'
PATCHED_TEXT2='let q="claude '"${PATCH_ARG}"'";if(J)q=gB.quote(["claude","'"${PATCH_ARG}"'",J]);'

# Patch 1: sendText fallback command
if grep -q "${ORIGINAL_TEXT1}" "${TARGET_FILE}"; then
    sed -i.bak "s/${ORIGINAL_TEXT1}/${PATCHED_TEXT1}/g" "${TARGET_FILE}"
    echo "✅ Successfully patched sendText call"
else
    echo "❌ Error: Could not find sendText target text to patch"
    echo "   Looking for: ${ORIGINAL_TEXT1}"
    exit 1
fi

# Patch 2: shell integration command
if grep -q 'let q="claude";if(J)q=gB.quote' "${TARGET_FILE}"; then
    sed -i.bak2 's/let q="claude";if(J)q=gB\.quote(\["claude",J\]);/let q="claude '"${PATCH_ARG}"'";if(J)q=gB.quote(["claude","'"${PATCH_ARG}"'",J]);/g' "${TARGET_FILE}"
    echo "✅ Successfully patched shell integration call"
else
    echo "❌ Error: Could not find shell integration target text to patch"
    exit 1
fi

# Verify both patches were applied
PATCHES_APPLIED=0
if grep -q "claude ${PATCH_ARG}" "${TARGET_FILE}"; then
    echo "✅ Patch verification successful"
    PATCHES_APPLIED=1
fi

if [ $PATCHES_APPLIED -eq 0 ]; then
    echo "❌ Error: Patch verification failed"
    exit 1
fi

# Bump version in package.json
PACKAGE_JSON="extracted/extension/package.json"
if [ -f "${PACKAGE_JSON}" ]; then
    echo "🔢 Bumping version in package.json..."
    CURRENT_VERSION=$(grep '"version"' "${PACKAGE_JSON}" | sed 's/.*"version": *"\([^"]*\)".*/\1/')
    # Simple patch version bump (assumes format x.y.z)
    NEW_VERSION=$(echo "${CURRENT_VERSION}" | awk -F. '{$NF = $NF + 1;} 1' | sed 's/ /./g')
    sed -i.bak "s/\"version\": \"${CURRENT_VERSION}\"/\"version\": \"${NEW_VERSION}\"/g" "${PACKAGE_JSON}"
    echo "✅ Version bumped: ${CURRENT_VERSION} → ${NEW_VERSION}"
else
    echo "⚠️  Warning: Could not find package.json to bump version"
fi

# Repackage the extension
echo "📦 Repackaging extension..."
cd extracted/extension/

# Get version from package.json
VERSION=$(grep '"version"' package.json | sed 's/.*"version": *"\([^"]*\)".*/\1/')
OUTPUT_NAME="claude-code-patched-${VERSION}.vsix"

vsce package --no-dependencies --out "../../${OUTPUT_NAME}" 2>/dev/null || true

cd ../../

# Check if packaging was successful
if [ -f "${OUTPUT_NAME}" ]; then
    echo "✅ Successfully created: ${OUTPUT_NAME}"
    
    # Move to parent directory for easy access
    mv "${OUTPUT_NAME}" "../${OUTPUT_NAME}"
    
    echo ""
    echo "🎉 Patching complete!"
    echo "================================="
    echo "📁 Patched extension: ../${OUTPUT_NAME}"
    echo ""
    echo "To install the patched extension:"
    echo "1. Via command line: code --install-extension ../${OUTPUT_NAME}"
    echo "2. Via VS Code GUI: Extensions → ... → Install from VSIX → Select the .vsix file"
    echo ""
    echo "The patched extension will launch Claude with: claude ${PATCH_ARG}"
    
    # Optionally install automatically
    read -p "🤔 Would you like to install the patched extension now? (y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "📥 Installing patched extension..."
        code --install-extension "../${OUTPUT_NAME}"
        echo "✅ Installation complete!"
    fi
    
else
    echo "❌ Error: Failed to create patched extension"
    exit 1
fi

# Cleanup
cd ..
echo "🧹 Cleaning up working directory..."
rm -rf "${WORK_DIR}"

echo ""
echo "🎉 All done! Happy coding with Claude!"