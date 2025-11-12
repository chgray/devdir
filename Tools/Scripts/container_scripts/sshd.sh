#!/bin/bash

# SSHD Launch Script
# This script starts the SSH daemon

# Check if running as root (required for SSHD)
if [ "$EUID" -ne 0 ]; then
    echo "Error: SSHD must be run as root"
    echo "Please run with: sudo $0"
    exit 1
fi

# Configuration
SSHD_CONFIG="/etc/ssh/sshd_config"
SSHD_PORT=22
SSHD_PID_FILE="/var/run/sshd.pid"
users="/etc/samba/users.conf"

# Check if SSHD is already running
if [ -f "$SSHD_PID_FILE" ]; then
    if ps -p $(cat "$SSHD_PID_FILE") > /dev/null 2>&1; then
        echo "SSHD is already running (PID: $(cat $SSHD_PID_FILE))"
        exit 0
    else
        echo "Removing stale PID file"
        rm -f "$SSHD_PID_FILE"
    fi
fi

# Check if sshd binary exists
if ! command -v sshd &> /dev/null; then
    echo "Error: sshd command not found"
    echo "Please install OpenSSH server"
    exit 1
fi


# Process users using the add_users.sh script
if [ -f "$users" ] && [ -s "$users" ]; then
    echo -e "${CYAN}${BOLD}Processing users...${NC}"
    /usr/bin/add_users.sh "$users" --smb_config "$config" || { echo -e "${RED}✗ Failed to process users${NC}"; exit 1; }
else
    echo -e "${YELLOW}⚠ Warning: Users file $users does not exist or is empty. Skipping user processing.${NC}"
fi



# Check if config file exists
if [ ! -f "$SSHD_CONFIG" ]; then
    echo "Warning: SSHD config file not found at $SSHD_CONFIG"
    echo "Using default configuration"
fi

# Generate host keys if they don't exist
echo "Checking SSH host keys..."
for key_type in rsa ecdsa ed25519; do
    key_file="/etc/ssh/ssh_host_${key_type}_key"
    if [ ! -f "$key_file" ]; then
        echo "Generating $key_type host key..."
        ssh-keygen -t $key_type -f "$key_file" -N ""
    fi
done

# Test configuration
echo "Testing SSHD configuration..."
if ! sshd -t -f "$SSHD_CONFIG" 2>/dev/null; then
    echo "Error: SSHD configuration test failed"
    echo "Running verbose test:"
    sshd -t -f "$SSHD_CONFIG"
    exit 1
fi

# Start SSHD
echo "Starting SSHD on port $SSHD_PORT... with config $SSHD_CONFIG"
if [ -f "$SSHD_CONFIG" ]; then
    /usr/bin/sshd -f "$SSHD_CONFIG"
else
    /usr/bin/sshd
fi

# Check if SSHD started successfully
while true; do
    sleep 5
    if pgrep -x sshd > /dev/null; then
        echo "SSHD running pid=$(pgrep -x sshd | head -1)"
    else
        echo "Error: Failed to start SSHD"
        exit 1
    fi
done