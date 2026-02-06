#!/bin/bash
# OpenClaw Voice Terminal - Build Script
# This script builds the app for deployment to a physical iPad

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_PATH="${PROJECT_DIR}/OpenClawVoice/OpenClawVoice.xcodeproj"
SCHEME="OpenClawVoice"
BUILD_DIR="${PROJECT_DIR}/build"
ARCHIVE_PATH="${BUILD_DIR}/OpenClawVoice.xcarchive"

echo -e "${GREEN}=== OpenClaw Voice Terminal Build Script ===${NC}"
echo ""

# Check for Xcode
if ! command -v xcodebuild &> /dev/null; then
    echo -e "${RED}Error: Xcode command line tools not found.${NC}"
    echo "Please install Xcode from the App Store and run: xcode-select --install"
    exit 1
fi

# Display Xcode version
echo -e "${YELLOW}Xcode version:${NC}"
xcodebuild -version
echo ""

# Clean previous builds
echo -e "${YELLOW}Cleaning previous builds...${NC}"
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}"

# Build for device (Release)
echo -e "${YELLOW}Building for iOS device (Release)...${NC}"
xcodebuild \
    -project "${PROJECT_PATH}" \
    -scheme "${SCHEME}" \
    -configuration Release \
    -destination 'generic/platform=iOS' \
    -archivePath "${ARCHIVE_PATH}" \
    archive \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGNING_ALLOWED=NO

if [ $? -eq 0 ]; then
    echo ""
    echo -e "${GREEN}=== Build Successful! ===${NC}"
    echo -e "Archive location: ${ARCHIVE_PATH}"
    echo ""
    echo -e "${YELLOW}Next steps:${NC}"
    echo "1. Open the project in Xcode: open ${PROJECT_PATH}"
    echo "2. Sign in with your Apple ID in Xcode > Settings > Accounts"
    echo "3. Select a development team in the project settings"
    echo "4. Connect your iPad and run the app"
else
    echo -e "${RED}Build failed!${NC}"
    exit 1
fi
