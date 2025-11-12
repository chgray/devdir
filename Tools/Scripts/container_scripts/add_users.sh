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

# This function checks for the existence of a specified Samba user and group. If the user does not exist,
# it creates a new user with the provided username, user ID (UID), group name, group ID (GID).
# All passwords are set to "password" by default.
# If the user already exists, it updates the user's UID and group association as necessary,
# and updates the password in the Samba database. The function ensures that the group also exists,
# creating it if necessary, and modifies the group ID if it differs from the provided value.
add_user() {
    local cfg="$1"
    local username="$2"
    local uid="$3"
    local groupname="$4"
    local gid="$5"
    local homedir="$6"
    local password="password"

    echo -e "${CYAN}${BOLD}=== Processing User ===${NC}"
    echo -e "${BLUE}Username:${NC} $username"
    echo -e "${BLUE}UID:${NC} $uid"
    echo -e "${BLUE}Group:${NC} $groupname"
    echo -e "${BLUE}GID:${NC} $gid"
    echo -e "${BLUE}Home Directory:${NC} $homedir"
    echo -e "${BLUE}Config File:${NC} $cfg"
    echo ""


    # Check if the smb group exists, if not, create it
    if ! getent group "$groupname" &>/dev/null; then
        [[ "$groupname" != "smb" ]] && echo -e "${YELLOW}⚙ Group $groupname does not exist, creating group...${NC}"
        groupadd -o -g "$gid" "$groupname" > /dev/null || { echo -e "${RED}✗ Failed to create group $groupname${NC}"; return 1; }
    else
        # Check if the gid right,if not, change it
        local current_gid
        current_gid=$(getent group "$groupname" | cut -d: -f3)
        if [[ "$current_gid" != "$gid" ]]; then
            [[ "$groupname" != "smb" ]] && echo -e "${YELLOW}⚙ Group $groupname exists but GID differs, updating GID...${NC}"
            groupmod -o -g "$gid" "$groupname" > /dev/null || { echo -e "${RED}✗ Failed to update GID for group $groupname${NC}"; return 1; }
        fi
    fi

    # Check if the user already exists, if not, create it
    if ! id "$username" &>/dev/null; then
        extra_args=()
        if [[ -n "$cfg" ]]; then
             adduser -s /sbin/nologin -G "$groupname" -u "$uid" "$username" || { echo -e "${RED}✗ Failed to create user $username${NC}"; return 1; }
        else
             adduser -G "$groupname" -u "$uid" "$username" || { echo -e "${RED}✗ Failed to create user $username${NC}"; return 1; }
        fi
        echo -e "${GREEN} Adding user ${username}${NC}"
    else
        # Check if the uid right,if not, change it
        local current_uid
        current_uid=$(id -u "$username")
        if [[ "$current_uid" != "$uid" ]]; then
            echo -e "${YELLOW}⚙ User $username exists but UID differs, updating UID...${NC}"
            usermod -o -u "$uid" "$username" > /dev/null || { echo -e "${RED}✗ Failed to update UID for user $username${NC}"; return 1; }
        fi

        # Update user's group
        usermod -g "$groupname" "$username" > /dev/null || { echo -e "${RED}✗ Failed to update group for user $username${NC}"; return 1; }
    fi

    # Set Password
    echo $password | passwd $username --stdin

    usermod -aG sudo $username

    #
    # Check if the user is a samba user (only if config file exists and is not empty)
    #   - if the user is an smb user, update the passwd
    #   - if the user isnt an SMB suer, create the user using smbpasswd
    #
    if [[ -f "$cfg" && -s "$cfg" ]]; then
        pdb_output=$(pdbedit -s "$cfg" -L)  #Do not combine the two commands into one, as this could lead to issues with the execution order and proper passing of variables.
        if echo "$pdb_output" | grep -q "^$username:"; then
                # If the user is a samba user, update its password in case it changed
                echo -e "$password\n$password" | smbpasswd -c "$cfg" -s "$username" > /dev/null || { echo -e "${RED}✗ Failed to update Samba password for $username${NC}"; return 1; }
                echo -e "${GREEN} Added $username to smb, with smbpasswd ${NC}"
        else
            # If the user is not a samba user, create it and set a password
            echo -e "$password\n$password" | smbpasswd -a -c "$cfg" -s "$username" > /dev/null || { echo -e "${RED}✗ Failed to add Samba user $username${NC}"; return 1; }
            echo -e "${GREEN}✓ User $username has been added to Samba and password set.${NC}"
        fi
    else
        echo -e "${YELLOW}⚠ Skipping Samba user configuration (config file missing or empty)${NC}"
    fi

    return 0
}

# Main script execution
# Set default values for optional parameters
smb_config=""
users=""

# Function to show usage
show_usage() {
    echo "Usage: $0 USERS_FILE [OPTIONS]"
    echo ""
    echo "Arguments:"
    echo "  USERS_FILE              Users configuration file (required)"
    echo ""
    echo "Options:"
    echo "  -s, --smb_config FILE       Samba config file (default: /etc/samba/smb.conf)"
    echo "  -h, --help              Show this help message"
    echo ""
    echo "Example:"
    echo "  $0 users.conf"
    echo "  $0 users.conf --smb_config /custom/smb.conf"
}

# Check if no arguments provided
if [[ $# -eq 0 ]]; then
    echo -e "${RED}Error: Users configuration file is required${NC}"
    echo ""
    show_usage
    exit 1
fi

# Check for help flag first
if [[ "$1" == "-h" ]] || [[ "$1" == "--help" ]]; then
    show_usage
    exit 0
fi

# First argument is the users file (required)
users="$1"
shift

# Parse remaining command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -s|--smb_config)
            smb_config="$2"
            shift 2
            ;;
        -h|--help)
            show_usage
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            echo ""
            show_usage
            exit 1
            ;;
    esac
done

# Startup banner
echo -e "${CYAN}${BOLD}==================================${NC}"
echo -e "${CYAN}${BOLD}     Add Users Script             ${NC}"
echo -e "${CYAN}${BOLD}==================================${NC}"
echo ""

echo -e "${MAGENTA}Configuration Settings:${NC}"
echo -e "${BLUE}  SMB Config File:${NC} $smb_config"
echo -e "${BLUE}  Users File:${NC} $users"
echo ""

# Check if users file exists and is not a directory
if [ -d "$users" ]; then
    echo -e "${RED}${BOLD}✗ Error: The file $users is a directory, not a file!${NC}"
    exit 1
fi

if [ ! -f "$users" ]; then
    echo -e "${RED}${BOLD}✗ Error: The file $users does not exist!${NC}"
    exit 1
fi

if [ ! -s "$users" ]; then
    echo -e "${YELLOW}⚠ Warning: The file $users is empty!${NC}"
    exit 0
fi

# Check if config file exists
if [ ! -f "$smb_config" ]; then
    echo -e "${YELLOW}⚠ Warning: Config file $smb_config does not exist. Samba user operations will be skipped.${NC}"
fi

# Process users from the configuration file
echo -e "${CYAN}${BOLD}Processing users from $users...${NC}"
echo ""

while IFS= read -r line || [[ -n ${line} ]]; do

    # Skip lines that are comments or empty
    [[ "$line" =~ ^#.*$ || -z "$line" ]] && continue

    # Split each line by colon and assign to variables
    IFS=':' read -r username uid groupname gid homedir <<< "$line"

    # Check if all required fields are present
    if [[ -z "$username" || -z "$uid" || -z "$groupname" || -z "$gid" || -z "$homedir" ]]; then
        echo -e "${RED}✗ Error: Missing required field(s) in line: $line${NC}"
        echo -e "${RED}  All fields are required: username:uid:groupname:gid:homedir${NC}"
        exit 1
    fi

    # Call the function with extracted values
    add_user "$smb_config" "$username" "$uid" "$groupname" "$gid" "$homedir" || { echo -e "${RED}✗ Failed to add user $username${NC}"; exit 1; }

done < <(tr -d '\r' < "$users")

echo -e "${GREEN}${BOLD}✓ All users have been processed successfully!${NC}"
echo ""
