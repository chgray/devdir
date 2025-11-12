# Container Specification

## Overview

This project provides a collection of Linux-based containers built from a Fedora base image. The containers are designed to be simple, preconfigured, and capable of performing console tasks as well as running system services.

## Purpose

1. **Linux-based containers** - All containers built from a Fedora base image
2. **Simple and preconfigured** - Ready to use with minimal setup
3. **Versatile execution** - Perform console tasks and run system services
4. **Docker-based** - Built upon Docker container technology
5. **Service orchestration** - Services use script-launched containers with docker-compose

## Naming

1. **UTILITY_CONTAINER** a term that describes a Docker container, that indicates conformance with the UTILITY_CONTAINER specficitation

## Configuration

Each UTILITY_CONTAINER must include a JSON configuration file (`UtilityConfig.<UTILITY_CONTAINER_NAME>.json`) that defines its metadata, build instructions, and file copy operations. This configuration enables standardized container construction and ensures containers can operate standalone with read-only filesystems. The JSON format specifies essential properties including container name, tag, Dockerfile location, and copy operations needed to prepare files during the Docker build process.

For complete details on the JSON configuration format, schema, and validation rules, see the [Utility Container Specification](./Specs/UTILITY.CONTAINER.SPEC.md).

## Architecture

### Container Design

1. **Base Image**: Fedora Docker image
2. **Standalone Operation**: Containers work 100% standalone and are read-only
3. **Optional Data Mounting**: Launch scripts can mount the local filesystem to `/data` within containers

### Directory Structure

```
.
└── Specs/          # Mini specs for tools, config files, etc
├── Containers/     # Dockerfile definitions for each container
├── Services/       # docker-compose.yml files for services
└── Scripts/        # Utility scripts for management
```

## Build Process

### Building Containers

Use the `BuildAndPublishContainers.sh` script to build all containers:

```bash
./BuildAndPublishContainers.sh
```

This script will:
- Recursively scan the `Containers/` directory
- Identify all Dockerfile-based containers
- Build each container image
- Optionally publish to a container registry

## Usage

**Important**: Do not use `docker run` or `docker-compose` commands directly. This project provides wrapper scripts that handle proper configuration, mounting, and lifecycle management.

### Running Containers Locally

Use the `onLinux` script to run containers on your local system:

```bash
./onLinux <container-name> [arguments]
```

The `onLinux` script will:
- Launch the specified container with proper configuration
- Handle data mounting to `/data` automatically
- Manage container lifecycle and cleanup

### Managing Services

Use the `Scripts/Launch.sh` script to start and stop services with docker-compose:

```bash
# Start a service
./Scripts/Launch.sh start <service-name>

# Stop a service
./Scripts/Launch.sh stop <service-name>
```

The `Launch.sh` script will:
- Locate the appropriate docker-compose configuration in `Services/`
- Handle proper startup and shutdown sequences
- Manage service dependencies and networking

## Features

- **Read-only containers**: Enhanced security through immutable container filesystems
- **Fedora-based**: Leverages a stable, well-maintained Linux distribution
- **Modular design**: Each container serves a specific purpose
- **Easy deployment**: Automated build and launch scripts
