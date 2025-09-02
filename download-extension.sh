#!/bin/bash

# Claude Code VS Code Extension Downloader
# Downloads the official Claude Code extension from the VS Code Marketplace

set -e  # Exit on any error

EXTENSION_ID="Anthropic.claude-code"
WORK_DIR="claude-code-download-$(date +%Y%m%d_%H%M%S)"

echo "📥 Claude Code Extension Downloader"
echo "===================================="
echo "This will download the official ${EXTENSION_ID} extension from the VS Code Marketplace."
echo ""

# Parse command line arguments
OUTPUT_DIR=""
EXTRACT=false
CLEAN=true

usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -o, --output DIR    Output directory (default: current directory)"
    echo "  -e, --extract       Extract the .vsix file after download"
    echo "  -k, --keep-temp     Keep temporary working directory"
    echo "  -h, --help          Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0                                    # Download to current directory"
    echo "  $0 --output ~/Downloads               # Download to specific directory"
    echo "  $0 --extract                          # Download and extract"
    echo "  $0 --extract --keep-temp              # Extract and keep working files"
    exit 0
}

while [[ $# -gt 0 ]]; do
    case $1 in
        -o|--output)
            OUTPUT_DIR="$2"
            shift 2
            ;;
        -e|--extract)
            EXTRACT=true
            shift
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
            usage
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

echo "📁 Output directory: $OUTPUT_DIR"
echo "📦 Extract after download: $EXTRACT"
echo "🧹 Clean temporary files: $CLEAN"
echo ""

# Create working directory
echo "📁 Creating working directory: ${WORK_DIR}"
mkdir -p "${WORK_DIR}"
cd "${WORK_DIR}"

# Download the extension
echo "⬇️  Downloading ${EXTENSION_ID} extension..."
if ! curl -L "https://marketplace.visualstudio.com/_apis/public/gallery/publishers/Anthropic/vsextensions/claude-code/latest/vspackage" -o claude-code-original.vsix; then
    echo "❌ Error: Failed to download extension"
    exit 1
fi

# Get file size for verification
FILE_SIZE=$(stat -f%z claude-code-original.vsix 2>/dev/null || stat -c%s claude-code-original.vsix 2>/dev/null || echo "unknown")
echo "✅ Downloaded successfully (${FILE_SIZE} bytes)"

# Move to output directory
FINAL_PATH="${OUTPUT_DIR}/claude-code-original.vsix"
mv claude-code-original.vsix "$FINAL_PATH"
echo "📁 Saved to: $FINAL_PATH"

# Extract if requested
if [ "$EXTRACT" = true ]; then
    echo ""
    echo "📦 Extracting extension..."
    EXTRACT_DIR="${OUTPUT_DIR}/claude-code-extracted"
    
    # Remove existing extraction directory
    if [ -d "$EXTRACT_DIR" ]; then
        echo "🗑️  Removing existing extraction directory..."
        mv "$EXTRACT_DIR" "${EXTRACT_DIR}.backup.$(date +%Y%m%d_%H%M%S)"
    fi
    
    # Check file type and extract accordingly
    echo "🔍 Checking file format..."
    FILE_TYPE=$(file "$FINAL_PATH")
    
    if echo "$FILE_TYPE" | grep -q "gzip"; then
        echo "📦 Extracting gzip compressed extension..."
        mkdir -p "$EXTRACT_DIR" && cd "$EXTRACT_DIR" && gunzip -c "$FINAL_PATH" | tar -xf -
        cd - > /dev/null
    elif echo "$FILE_TYPE" | grep -q "Zip"; then
        echo "📦 Extracting ZIP extension..."
        if ! unzip -q "$FINAL_PATH" -d "$EXTRACT_DIR"; then
            echo "❌ Error: Failed to extract ZIP extension"
            exit 1
        fi
    else
        # Try treating as ZIP anyway (some systems don't detect properly)
        echo "📦 Attempting ZIP extraction..."
        if ! unzip -q "$FINAL_PATH" -d "$EXTRACT_DIR" 2>/dev/null; then
            # If ZIP fails, try copying to .zip extension and extracting
            echo "📦 Trying alternative extraction method..."
            cp "$FINAL_PATH" "${FINAL_PATH}.zip"
            if ! unzip -q "${FINAL_PATH}.zip" -d "$EXTRACT_DIR"; then
                echo "❌ Error: Failed to extract extension with any method"
                echo "File type detected: $FILE_TYPE"
                exit 1
            fi
        fi
    fi
    
    if [ -d "$EXTRACT_DIR" ]; then
        echo "✅ Successfully extracted to: $EXTRACT_DIR"
        
        # Show structure
        echo ""
        echo "📋 Extension structure:"
        find "$EXTRACT_DIR" -type f | head -10 | sed 's/^/  /'
        
        TOTAL_FILES=$(find "$EXTRACT_DIR" -type f | wc -l)
        echo "  ... and $(($TOTAL_FILES - 10)) more files" 
        echo ""
        echo "📄 Key files:"
        echo "  - Extension code: $EXTRACT_DIR/extension/extension.js"
        echo "  - Package info: $EXTRACT_DIR/extension/package.json"
        echo "  - Settings schema: $EXTRACT_DIR/extension/claude-code-settings.schema.json"
    else
        echo "❌ Error: Failed to extract extension"
        exit 1
    fi
fi

echo ""
echo "🎉 Download complete!"
echo "====================================="
echo "📁 Downloaded file: $FINAL_PATH"

if [ "$EXTRACT" = true ]; then
    echo "📦 Extracted to: $EXTRACT_DIR"
    echo ""
    echo "Next steps:"
    echo "  - Examine the extracted files to understand the extension structure"
    echo "  - Use the patch scripts to modify the extension behavior"
    echo "  - See README.md for more information about patching"
else
    echo ""
    echo "Next steps:"
    echo "  - Install with: code --install-extension '$FINAL_PATH'"
    echo "  - Extract with: $0 --extract"
    echo "  - Use patch scripts to modify behavior (see README.md)"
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
echo "✨ All done! Happy coding with Claude!"