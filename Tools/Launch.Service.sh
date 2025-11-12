#!/usr/bin/env bash
set -Eeuo pipefail

# Color definitions
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Default values
SSH=false
HTTPD=false
SMBD=false
COMPOSE_FILE=""
SHUTDOWN=false

# Function to show usage
show_usage() {
    echo "Usage: $0 COMPOSE_FILE [OPTIONS]"
    echo ""
    echo "Arguments:"
    echo "  COMPOSE_FILE        Path to docker-compose.yml file (required)"
    echo ""
    echo "Options:"
    echo "  --ssh               Launch SSH container (at least one service required)"
    echo "  --httpd             Launch HTTPD container (at least one service required)"
    echo "  --smbd              Launch Samba container (at least one service required)"
    echo "  --shutdown          Shutdown containers"
    echo "  -h, --help          Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 compose.yml --ssh"
    echo "  $0 compose.yml --httpd"
    echo "  $0 compose.yml --smbd"
    echo "  $0 compose.yml --ssh --httpd --smbd"
    echo "  $0 compose.yml --shutdown"
}

# Check if no arguments provided
if [[ $# -eq 0 ]]; then
    echo -e "${RED}Error: Compose file is required${NC}"
    echo ""
    show_usage
    exit 1
fi

# Check for help flag first
if [[ "$1" == "-h" ]] || [[ "$1" == "--help" ]]; then
    show_usage
    exit 0
fi

# First argument is the compose file (required)
COMPOSE_FILE="$1"
shift

# Derive project name from compose file directory
COMPOSE_DIR=$(dirname "$COMPOSE_FILE")
PROJECT_NAME=$(basename "$COMPOSE_DIR" | tr '[:upper:]' '[:lower:]' | tr '_' '_')

# Parse remaining command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --ssh)
            SSH=true
            shift
            ;;
        --httpd)
            HTTPD=true
            shift
            ;;
        --smbd)
            SMBD=true
            shift
            ;;
        --shutdown)
            SHUTDOWN=true
            shift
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

# Build profiles string
PROFILES=""
if [[ "$SSH" == true ]]; then
    PROFILES="$PROFILES --profile sshd"
fi
if [[ "$HTTPD" == true ]]; then
    PROFILES="$PROFILES --profile httpd"
fi
if [[ "$SMBD" == true ]]; then
    PROFILES="$PROFILES --profile smb"
fi

# Handle shutdown mode
if [[ "$SHUTDOWN" == true ]]; then
    # Validate that compose file exists
    if [[ ! -f "$COMPOSE_FILE" ]]; then
        echo -e "${RED}Error: Compose file '$COMPOSE_FILE' does not exist${NC}"
        exit 1
    fi

    # Validate that at least one service is specified for shutdown
    if [[ "$SSH" == false && "$HTTPD" == false && "$SMBD" == false ]]; then
        echo -e "${RED}Error: At least one service (--ssh, --httpd, or --smbd) must be specified for shutdown${NC}"
        echo ""
        show_usage
        exit 1
    fi

    echo -e "${CYAN}${BOLD}==================================${NC}"
    echo -e "${CYAN}${BOLD}     Container Shutdown Script    ${NC}"
    echo -e "${CYAN}${BOLD}==================================${NC}"
    echo ""
    echo -e "${YELLOW}Shutting down containers...${NC}"
    echo -e "${BLUE}Running: docker-compose -f $COMPOSE_FILE -p $PROJECT_NAME $PROFILES down${NC}"
    docker-compose -f "$COMPOSE_FILE" -p "$PROJECT_NAME" $PROFILES down
    echo -e "${GREEN}${BOLD}✓ Services shutdown successfully!${NC}"
    exit 0
fi

# Validate that at least one service is specified
if [[ "$SSH" == false && "$HTTPD" == false && "$SMBD" == false ]]; then
    echo -e "${RED}Error: At least one service (--ssh, --httpd, or --smbd) must be specified${NC}"
    echo ""
    show_usage
    exit 1
fi

# Validate that compose file exists
if [[ ! -f "$COMPOSE_FILE" ]]; then
    echo -e "${RED}Error: Compose file '$COMPOSE_FILE' does not exist${NC}"
    exit 1
fi

# Startup banner
echo -e "${CYAN}${BOLD}==================================${NC}"
echo -e "${CYAN}${BOLD}     Container Launch Script      ${NC}"
echo -e "${CYAN}${BOLD}==================================${NC}"
echo ""

# Show configuration
echo -e "${BLUE}Configuration:${NC}"
echo -e "  Compose File: $COMPOSE_FILE"
echo -e "  SSH: $SSH"
echo -e "  HTTPD: $HTTPD"
echo -e "  SMBD: $SMBD"
echo ""

# Launch containers
echo -e "${GREEN}Launching containers using docker-compose...${NC}"

echo -e "${BLUE}Running: docker-compose -f $COMPOSE_FILE -p $PROJECT_NAME $PROFILES up -d --build${NC}"
docker-compose -f "$COMPOSE_FILE" -p "$PROJECT_NAME" $PROFILES up -d --build

echo -e "${GREEN}${BOLD}✓ Services launched successfully!${NC}"
echo -e "${YELLOW}Services will persist across reboots (restart: unless-stopped)${NC}"

echo ""
echo -e "${CYAN}To view running containers: ${BOLD}docker ps${NC}"
