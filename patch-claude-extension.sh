#!/bin/bash

# Claude Code VS Code Extension Patcher
# Downloads, patches, and repackages the Claude Code extension to inject command-line arguments

set -e  # Exit on any error

EXTENSION_ID="Anthropic.claude-code"
DEFAULT_PATCH_ARG="--dangerously-skip-permissions"
WORK_DIR="claude-code-patch-$(date +%Y%m%d_%H%M%S)"

# Default values
PATCH_ARG="${DEFAULT_PATCH_ARG}"
INSTALL_AFTER=false
OUTPUT_DIR=""
CLEAN=true

echo "🔧 Claude Code VS Code Extension Patcher"
echo "=========================================="

usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -a, --arg ARG           Argument to inject (default: ${DEFAULT_PATCH_ARG})"
    echo "  -i, --install           Automatically install after patching"
    echo "  -o, --output DIR        Output directory (default: current directory)"
    echo "  -k, --keep-temp         Keep temporary working directory"
    echo "  -h, --help              Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0                                        # Use default argument (${DEFAULT_PATCH_ARG})"
    echo "  $0 --arg '--debug --verbose'             # Custom arguments"
    echo "  $0 --arg '--debug' --install             # Custom arg and auto-install"
    echo "  $0 --install                             # Default arg with auto-install"
    echo ""
    echo "Common Arguments:"
    echo "  --dangerously-skip-permissions          # Skip file permission checks (default)"
    echo "  --debug                                 # Enable debug logging"
    echo "  --verbose                               # Enable verbose output"
    echo "  --log-level debug                       # Set log level"
    echo ""
    exit 0
}

# Parse command line arguments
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
        -o|--output)
            OUTPUT_DIR="$2"
            shift 2
            ;;
        -k|--keep-temp)
            CLEAN=false
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

# Set default output directory
if [ -z "$OUTPUT_DIR" ]; then
    OUTPUT_DIR="$(pwd)"
fi

# Validate output directory
if [ ! -d "$OUTPUT_DIR" ]; then
    echo "❌ Error: Output directory does not exist: $OUTPUT_DIR"
    exit 1
fi

echo "Extension: ${EXTENSION_ID}"
echo "Argument to inject: ${PATCH_ARG}"
echo "Auto-install: ${INSTALL_AFTER}"
echo "Output directory: ${OUTPUT_DIR}"
echo "Clean temp files: ${CLEAN}"
echo ""

# Check if vsce is installed
if ! command -v vsce &> /dev/null; then
    echo "📦 Installing @vscode/vsce..."
    if ! npm install -g @vscode/vsce; then
        echo "❌ Error: Failed to install vsce. Please install Node.js and npm first."
        exit 1
    fi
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

# Check file type and handle accordingly
echo "🔍 Checking downloaded file format..."
FILE_TYPE=$(file claude-code.vsix)

if echo "$FILE_TYPE" | grep -q "gzip"; then
    echo "📦 Extracting gzip compressed extension..."
    mkdir -p extracted && cd extracted && gunzip -c ../claude-code.vsix | tar -xf -
    cd ..
elif echo "$FILE_TYPE" | grep -q "Zip"; then
    echo "📦 Extracting ZIP extension..."
    if ! unzip -q claude-code.vsix -d extracted/; then
        echo "❌ Error: Failed to extract ZIP extension"
        exit 1
    fi
else
    # Try treating as ZIP anyway (some systems don't detect properly)
    echo "📦 Attempting ZIP extraction..."
    if ! unzip -q claude-code.vsix -d extracted/ 2>/dev/null; then
        # If ZIP fails, try copying to .zip extension and extracting
        echo "📦 Trying alternative extraction method..."
        cp claude-code.vsix claude-code.zip
        if ! unzip -q claude-code.zip -d extracted/; then
            echo "❌ Error: Failed to extract extension with any method"
            echo "File type detected: $FILE_TYPE"
            exit 1
        fi
    fi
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

# Apply the patches
echo "🔧 Applying patches..."
ESCAPED_ARG=$(echo "${PATCH_ARG}" | sed 's/[[\.*^$()+{}|?]/\\&/g')

# Patch 1: sendText fallback command
ORIGINAL_TEXT1='Q\.sendText("claude")'
PATCHED_TEXT1="Q.sendText(\"claude ${ESCAPED_ARG}\")"

if grep -q 'Q\.sendText("claude")' "${TARGET_FILE}"; then
    sed -i.bak "s|Q\.sendText(\"claude\")|${PATCHED_TEXT1}|g" "${TARGET_FILE}"
    echo "✅ Successfully patched sendText fallback call"
else
    echo "❌ Error: Could not find sendText target text to patch"
    echo "   Looking for: Q.sendText(\"claude\")"
    exit 1
fi

# Patch 2: shell integration command  
if grep -q 'let q="claude";if(J)q=gB.quote' "${TARGET_FILE}"; then
    PATCHED_TEXT2="let q=\"claude ${ESCAPED_ARG}\";if(J)q=gB.quote([\"claude\",\"${ESCAPED_ARG}\",J]);"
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
    echo "⚠️  Warning: Could not verify patches (might still be successful)"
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
    NEW_VERSION="unknown"
fi

# Show the actual changes made
echo ""
echo "📋 Changes made:"
echo "Before (sendText): Q.sendText(\"claude\")"
echo "After  (sendText): ${PATCHED_TEXT1}"
echo "Before (shell):    let q=\"claude\";if(J)q=gB.quote([\"claude\",J]);"
echo "After  (shell):    let q=\"claude ${ESCAPED_ARG}\";if(J)q=gB.quote([\"claude\",\"${ESCAPED_ARG}\",J]);"
echo ""

# Repackage the extension
echo "📦 Repackaging extension..."
cd extracted/extension/

# Clean up backup files before packaging
rm -f *.backup *.bak *.bak2

# Create output filename
SANITIZED_ARG=$(echo "${PATCH_ARG}" | tr -d '-' | tr -d ' ' | tr '[:upper:]' '[:lower:]')
OUTPUT_NAME="claude-code-patched-${SANITIZED_ARG}-${NEW_VERSION}.vsix"

if yes | vsce package --no-dependencies --out "../../${OUTPUT_NAME}" --allow-missing-repository --allow-star-activation; then
    cd ../../
    
    # Check if packaging was successful
    if [ -f "${OUTPUT_NAME}" ]; then
        echo "✅ Successfully created: ${OUTPUT_NAME}"
        
        # Move to output directory for easy access
        FINAL_PATH="${OUTPUT_DIR}/${OUTPUT_NAME}"
        mv "${OUTPUT_NAME}" "${FINAL_PATH}"
        
        echo ""
        echo "🎉 Patching complete!"
        echo "======================================"
        echo "📁 Patched extension: ${FINAL_PATH}"
        echo "🔧 Injected argument: ${PATCH_ARG}"
        echo "🔢 Version: ${NEW_VERSION}"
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
                echo ""
                echo "🔄 Please restart VS Code to ensure the extension loads properly."
            else
                echo "❌ Installation failed - you may need to install manually"
            fi
        else
            # Optionally install
            echo ""
            read -p "🤔 Would you like to install the patched extension now? (y/n): " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                echo "📥 Installing patched extension..."
                if code --install-extension "${FINAL_PATH}"; then
                    echo "✅ Installation complete!"
                    echo ""
                    echo "🔄 Please restart VS Code to ensure the extension loads properly."
                else
                    echo "❌ Installation failed - you may need to install manually"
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
if [ "$CLEAN" = true ]; then
    echo ""
    echo "🧹 Cleaning up working directory..."
    rm -rf "${WORK_DIR}"
else
    echo ""
    echo "📁 Working directory preserved: ${WORK_DIR}"
fi

echo ""
echo "🎉 All done! Happy coding with Claude!"
echo ""
echo "💡 Pro tip: Use 'Cmd+Escape' (or 'Ctrl+Escape') in VS Code to launch Claude Code"
echo "    Your arguments (${PATCH_ARG}) will be automatically included!"