#!/bin/bash
# OpenClaw Voice Terminal - SSH Tunnel Setup Script
# Creates an SSH tunnel to your OpenClaw Gateway server

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

echo -e "${GREEN}=== OpenClaw SSH Tunnel Setup ===${NC}"
echo ""

# Default values
LOCAL_PORT=18789
REMOTE_PORT=18789

# Get server details
if [ -z "$1" ]; then
    echo -e "${YELLOW}Usage: $0 <user@server> [local_port] [remote_port]${NC}"
    echo ""
    echo "Example: $0 user@192.168.1.100"
    echo "Example: $0 user@myserver.local 18789 18789"
    echo ""
    read -p "Enter SSH connection string (user@server): " SSH_TARGET
else
    SSH_TARGET="$1"
fi

if [ -n "$2" ]; then
    LOCAL_PORT="$2"
fi

if [ -n "$3" ]; then
    REMOTE_PORT="$3"
fi

if [ -z "$SSH_TARGET" ]; then
    echo -e "${RED}Error: No SSH target specified${NC}"
    exit 1
fi

echo -e "${CYAN}Setting up SSH tunnel:${NC}"
echo "  Local:  localhost:${LOCAL_PORT}"
echo "  Remote: ${SSH_TARGET}:${REMOTE_PORT}"
echo ""

# Check for existing tunnel
EXISTING=$(lsof -i :${LOCAL_PORT} 2>/dev/null | grep LISTEN || true)
if [ -n "$EXISTING" ]; then
    echo -e "${YELLOW}Warning: Port ${LOCAL_PORT} is already in use${NC}"
    echo "$EXISTING"
    echo ""
    read -p "Kill existing process and continue? [y/N] " KILL_EXISTING
    if [ "$KILL_EXISTING" = "y" ] || [ "$KILL_EXISTING" = "Y" ]; then
        PID=$(echo "$EXISTING" | awk '{print $2}' | head -1)
        kill -9 "$PID" 2>/dev/null || true
        sleep 1
    else
        echo "Aborting."
        exit 1
    fi
fi

# Create the SSH tunnel
echo -e "${GREEN}Establishing SSH tunnel...${NC}"
echo "Press Ctrl+C to close the tunnel"
echo ""

ssh -N -L ${LOCAL_PORT}:localhost:${REMOTE_PORT} ${SSH_TARGET}
