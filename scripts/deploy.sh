#!/bin/bash
# OpenClaw Voice Terminal - Deploy Script
# Deploys the app to a connected iPad using ios-deploy or Xcode

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_PATH="${PROJECT_DIR}/OpenClawVoice/OpenClawVoice.xcodeproj"
SCHEME="OpenClawVoice"

echo -e "${GREEN}=== OpenClaw Voice Terminal Deploy Script ===${NC}"
echo ""

# Check if ios-deploy is available
if command -v ios-deploy &> /dev/null; then
    USE_IOS_DEPLOY=true
    echo -e "${CYAN}Found ios-deploy, will use it for deployment${NC}"
else
    USE_IOS_DEPLOY=false
    echo -e "${YELLOW}ios-deploy not found, will use xcodebuild${NC}"
    echo "To install ios-deploy: brew install ios-deploy"
fi

echo ""

# List connected devices
echo -e "${YELLOW}Checking for connected iOS devices...${NC}"
if [ "$USE_IOS_DEPLOY" = true ]; then
    DEVICES=$(ios-deploy -c 2>/dev/null || true)
    if [ -z "$DEVICES" ]; then
        echo -e "${RED}No iOS devices found!${NC}"
        echo "Please connect your iPad via USB and trust this computer."
        exit 1
    fi
    echo "$DEVICES"
else
    xcrun xctrace list devices 2>/dev/null | grep -E "iPad|iPhone" || {
        echo -e "${RED}No iOS devices found!${NC}"
        echo "Please connect your iPad via USB and trust this computer."
        exit 1
    }
fi

echo ""

# Build and run
echo -e "${YELLOW}Building and deploying to device...${NC}"
echo ""

if [ "$USE_IOS_DEPLOY" = true ]; then
    # Build first
    xcodebuild \
        -project "${PROJECT_PATH}" \
        -scheme "${SCHEME}" \
        -configuration Debug \
        -destination 'generic/platform=iOS' \
        -derivedDataPath "${PROJECT_DIR}/build/DerivedData" \
        build

    # Find the .app bundle
    APP_PATH=$(find "${PROJECT_DIR}/build/DerivedData" -name "*.app" -type d | head -1)

    if [ -z "$APP_PATH" ]; then
        echo -e "${RED}Could not find built app!${NC}"
        exit 1
    fi

    echo -e "${GREEN}Deploying ${APP_PATH}...${NC}"
    ios-deploy --bundle "$APP_PATH" --debug
else
    # Use xcodebuild to build and run directly
    xcodebuild \
        -project "${PROJECT_PATH}" \
        -scheme "${SCHEME}" \
        -configuration Debug \
        -destination 'platform=iOS,name=*' \
        build \
        | xcbeautify 2>/dev/null || cat

    echo ""
    echo -e "${GREEN}Build complete!${NC}"
    echo ""
    echo -e "${YELLOW}To deploy:${NC}"
    echo "1. Open the project in Xcode: open ${PROJECT_PATH}"
    echo "2. Select your connected iPad as the destination"
    echo "3. Press Cmd+R to build and run"
fi

echo ""
echo -e "${GREEN}=== Deployment Complete ===${NC}"
