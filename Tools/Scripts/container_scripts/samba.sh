#!/usr/bin/env bash
set -Eeuo pipefail

# Color definitions
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Startup banner
echo -e "${CYAN}${BOLD}==================================${NC}"
echo -e "${CYAN}${BOLD}     Samba Configuration Script   ${NC}"
echo -e "${CYAN}${BOLD}==================================${NC}"
echo ""

# Set variables for group and share directory
group="smb"
share="/storage"
secret="/run/secrets/pass"
config="/etc/samba/smb.conf"
users="/etc/samba/users.conf"

echo -e "${MAGENTA}Configuration Settings:${NC}"
echo -e "${BLUE}  Share Directory:${NC} $share"
echo -e "${BLUE}  Config File:${NC} $config"
echo -e "${BLUE}  Users File:${NC} $users"
echo -e "${BLUE}  Default Group:${NC} $group"
echo ""

# Create shared directory
mkdir -p "$share" || { echo -e "${RED}✗ Failed to create directory $share${NC}"; exit 1; }

# Check if the secret file exists and if its size is greater than zero
if [ -s "$secret" ]; then
    PASS=$(cat "$secret")
fi

# Check if config file is not a directory
if [ -d "$config" ]; then
    echo -e "${RED}${BOLD}✗ Error: The bind $config maps to a file that does not exist!${NC}"
    exit 1
fi

# Check if an external config file was supplied
if [ -f "$config" ] && [ -s "$config" ]; then
    # Inform the user we are using a custom configuration file.
    echo -e "${GREEN}${BOLD}✓ Using provided configuration file: $config${NC}"
else

    config="/etc/samba/smb.tmp"
    template="/etc/samba/smb.default"

    if [ ! -f "$template" ]; then
      echo -e "${RED}${BOLD}✗ Error: Your /etc/samba directory does not contain a valid smb.conf file!${NC}"
      exit 1
    fi

    # Generate a config file from template
    rm -f "$config"
    cp "$template" "$config"

    # Set custom display name if provided
    if [ -n "$NAME" ] && [[ "${NAME,,}" != "data" ]]; then
      sed -i "s/\[Data\]/\[$NAME\]/" "$config"
    fi

    # Update force user and force group in smb.conf
    sed -i "s/^\(\s*\)force user =.*/\1force user = $USER/" "$config"
    sed -i "s/^\(\s*\)force group =.*/\1force group = $group/" "$config"

    # Verify if the RW variable is equal to false (indicating read-only mode)
    if [[ "$RW" == [Ff0]* ]]; then
        # Adjust settings in smb.conf to set share to read-only
        sed -i "s/^\(\s*\)writable =.*/\1writable = no/" "$config"
        sed -i "s/^\(\s*\)read only =.*/\1read only = yes/" "$config"
    fi

fi

# Create directories if missing
mkdir -p /var/lib/samba/sysvol
mkdir -p /var/lib/samba/private
mkdir -p /var/lib/samba/bind-dns

# Process users using the add_users.sh script
if [ -f "$users" ] && [ -s "$users" ]; then
    echo -e "${CYAN}${BOLD}Processing users...${NC}"
    /usr/bin/add_users.sh "$users" --smb_config "$config" || { echo -e "${RED}✗ Failed to process users${NC}"; exit 1; }
else
    echo -e "${YELLOW}⚠ Warning: Users file $users does not exist or is empty. Skipping user processing.${NC}"
fi

# Store configuration location for Healthcheck
ln -sf "$config" /etc/samba.conf

# Set directory permissions
[ -d /run/samba/msg.lock ] && chmod -R 0755 /run/samba/msg.lock
[ -d /var/log/samba/cores ] && chmod -R 0700 /var/log/samba/cores
[ -d /var/cache/samba/msg.lock ] && chmod -R 0755 /var/cache/samba/msg.lock

echo -e "${GREEN}${BOLD}✓ Configuration complete!${NC}"
echo -e "${CYAN}${BOLD}Starting Samba daemon...${NC}"
echo -e "${CYAN}==================================${NC}"
echo ""

# Start the Samba daemon with the following options:
#  --configfile: Location of the configuration file.
#  --foreground: Run in the foreground instead of daemonizing.
#  --debug-stdout: Send debug output to stdout.
#  --debuglevel=1: Set debug verbosity level to 1.
#  --no-process-group: Don't create a new process group for the daemon.
exec smbd --configfile="$config" --foreground --debug-stdout --debuglevel=1 --no-process-group