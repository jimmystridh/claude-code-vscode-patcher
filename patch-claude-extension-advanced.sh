#!/bin/bash

# Claude Code VS Code Extension Patcher (Advanced)
# This script downloads, patches, and repackages the Claude Code extension
# to inject custom arguments into the claude command

set -e  # Exit on any error

EXTENSION_ID="Anthropic.claude-code"
DEFAULT_PATCH_ARG="--dangerously-skip-permissions"
WORK_DIR="claude-code-patch-$(date +%Y%m%d_%H%M%S)"

# Parse command line arguments
PATCH_ARG="${DEFAULT_PATCH_ARG}"
INSTALL_AFTER=false

usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -a, --arg ARG       Argument to inject (default: ${DEFAULT_PATCH_ARG})"
    echo "  -i, --install       Automatically install after patching"
    echo "  -h, --help          Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0                                    # Use default argument"
    echo "  $0 --arg '--debug --verbose'         # Custom arguments"
    echo "  $0 --install                         # Install after patching"
    exit 0
}

while [[ $# -gt 0 ]]; do
    case $1 in
        -a|--arg)
            PATCH_ARG="$2"
            shift 2
            ;;
        -i|--install)
            INSTALL_AFTER=true
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "Unknown option: $1"
            usage
            ;;
    esac
done

echo "🔧 Claude Code Extension Patcher (Advanced)"
echo "============================================="
echo "Extension: ${EXTENSION_ID}"
echo "Argument to inject: ${PATCH_ARG}"
echo "Auto-install: ${INSTALL_AFTER}"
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
if ! curl -L "https://marketplace.visualstudio.com/_apis/public/gallery/publishers/Anthropic/vsextensions/claude-code/latest/vspackage" -o claude-code.vsix; then
    echo "❌ Error: Failed to download extension"
    exit 1
fi

# Extract the extension
echo "📦 Extracting extension..."
if ! unzip -q claude-code.vsix -d extracted/; then
    echo "❌ Error: Failed to extract extension"
    exit 1
fi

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
ESCAPED_ARG=$(echo "${PATCH_ARG}" | sed 's/[[\.*^$()+{}|?]/\\&/g')

# Patch 1: sendText fallback command
ORIGINAL_TEXT1='Q\.sendText("claude")'
PATCHED_TEXT1="Q.sendText(\"claude ${ESCAPED_ARG}\")"

if grep -q 'Q\.sendText("claude")' "${TARGET_FILE}"; then
    sed -i.bak "s|Q\.sendText(\"claude\")|${PATCHED_TEXT1}|g" "${TARGET_FILE}"
    echo "✅ Successfully patched sendText call"
else
    echo "❌ Error: Could not find sendText target text to patch"
    echo "   Looking for: Q.sendText(\"claude\")"
    exit 1
fi

# Patch 2: shell integration command  
ORIGINAL_TEXT2='let q="claude";if(J)q=gB\.quote(\["claude",J\]);'
PATCHED_TEXT2="let q=\"claude ${ESCAPED_ARG}\";if(J)q=gB.quote([\"claude\",\"${ESCAPED_ARG}\",J]);"

if grep -q 'let q="claude";if(J)q=gB.quote' "${TARGET_FILE}"; then
    sed -i.bak2 "s|let q=\"claude\";if(J)q=gB\.quote(\[\"claude\",J\]);|${PATCHED_TEXT2}|g" "${TARGET_FILE}"
    echo "✅ Successfully patched shell integration call"
else
    echo "❌ Error: Could not find shell integration target text to patch"
    exit 1
fi

# Verify both patches were applied
PATCHES_APPLIED=0
if grep -q "claude.*${PATCH_ARG}" "${TARGET_FILE}"; then
    echo "✅ Patch verification successful"
    PATCHES_APPLIED=1
fi

if [ $PATCHES_APPLIED -eq 0 ]; then
    echo "⚠️  Warning: Could not verify patch (might still be successful)"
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

# Show the actual change made
echo ""
echo "📋 Changes made:"
echo "Before: Q.sendText(\"claude\")"
echo "After:  ${PATCHED_TEXT}"
echo ""

# Repackage the extension
echo "📦 Repackaging extension..."
cd extracted/extension/

# Get version from package.json
VERSION=$(grep '"version"' package.json | sed 's/.*"version": *"\([^"]*\)".*/\1/')
SANITIZED_ARG=$(echo "${PATCH_ARG}" | tr -d '- ' | tr '[:upper:]' '[:lower:]')
OUTPUT_NAME="claude-code-patched-${SANITIZED_ARG}-${VERSION}.vsix"

if vsce package --no-dependencies --out "../../${OUTPUT_NAME}" 2>/dev/null; then
    cd ../../
    
    # Check if packaging was successful
    if [ -f "${OUTPUT_NAME}" ]; then
        echo "✅ Successfully created: ${OUTPUT_NAME}"
        
        # Move to parent directory for easy access
        mv "${OUTPUT_NAME}" "../${OUTPUT_NAME}"
        FINAL_PATH="../${OUTPUT_NAME}"
        
        echo ""
        echo "🎉 Patching complete!"
        echo "======================================"
        echo "📁 Patched extension: ${FINAL_PATH}"
        echo "🔧 Injected argument: ${PATCH_ARG}"
        echo ""
        echo "To install the patched extension:"
        echo "1. Via command line: code --install-extension '${FINAL_PATH}'"
        echo "2. Via VS Code GUI: Extensions → ... → Install from VSIX → Select the .vsix file"
        echo ""
        echo "The patched extension will launch Claude with: claude ${PATCH_ARG}"
        
        # Install automatically if requested
        if [ "${INSTALL_AFTER}" = true ]; then
            echo ""
            echo "📥 Installing patched extension..."
            if code --install-extension "${FINAL_PATH}"; then
                echo "✅ Installation complete!"
            else
                echo "❌ Installation failed"
            fi
        else
            # Optionally install
            read -p "🤔 Would you like to install the patched extension now? (y/n): " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                echo "📥 Installing patched extension..."
                if code --install-extension "${FINAL_PATH}"; then
                    echo "✅ Installation complete!"
                else
                    echo "❌ Installation failed"
                fi
            fi
        fi
        
    else
        echo "❌ Error: Failed to create patched extension"
        exit 1
    fi
else
    echo "❌ Error: vsce package command failed"
    exit 1
fi

# Cleanup
cd ..
echo ""
echo "🧹 Cleaning up working directory..."
rm -rf "${WORK_DIR}"

echo ""
echo "🎉 All done! Happy coding with Claude!"