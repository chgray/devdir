# Utility Container Specification

## Overview

This specification defines the configuration format for UTILITY_CONTAINER instances. Each container must include a JSON configuration file that describes its metadata, build instructions, and file copy operations.

During docker construction, the JSON configuration is read and used to prepare and name the container appropriately. Because Docker does not permit including files from parent directories, this configuration file is used to copy files into a `_tmp` directory, enabling them to be included in the final Docker image. This design permits and enforces the requirement that containers work standalone and can be read-only.

## Required Files

1. `./Containers` directory
2. `./Containers/<UTILITY_CONTAINER_NAME>/Dockerfile.<UTILITY_CONTAINER_NAME>`
3. `./Containers/<UTILITY_CONTAINER_NAME>/UtilityConfig.<UTILITY_CONTAINER_NAME>.json`

## Dockerfile Naming Convention

Dockerfiles must follow the pattern: `Dockerfile.<UTILITY_CONTAINER_NAME>`

Examples:
- `Dockerfile.httpd`
- `Dockerfile.sshd`
- `Dockerfile.development`
- `Dockerfile.httpd.busywait`

## JSON Configuration Format

### Schema

```json
{
  "name": "string",
  "dockerfile": "string",
  "description": "string (optional)",
  "tag": "string",
  "preBuildScripts": [
    "string (optional)"
  ],
  "copyOperations": [
    {
      "source": "string",
      "destination": "string",
      "type": "file|directory",
      "recursive": "boolean (optional, default: true for directories)"
    }
  ]
}
```

### Field Descriptions

- **name**: The container name, may include repository prefix (e.g., "httpd" or "chgray123/httpd")
- **dockerfile**: Filename of the Dockerfile (must follow naming convention)
- **description**: Human-readable description of the container's purpose
- **tag**: Tag for the Docker image (e.g., "latest", "1.0.0", "dev")
- **preBuildScripts**: (Optional) Array of script paths to execute before container construction. Scripts are executed in order and are used to generate files needed for the build. For simple file copying, use copyOperations instead. Copy operations execute after all scripts complete.
- **copyOperations**: Array of file/directory copy operations to perform during build
  - **source**: Source path relative to the container directory
  - **destination**: Destination path inside the container
  - **type**: Either "file" or "directory"
  - **recursive**: For directories, whether to copy recursively (default: true)

## Examples

### Example 1: Simple HTTP Server Container

```json
{
  "name": "chgray123/httpd",
  "dockerfile": "Dockerfile.httpd",
  "description": "Apache HTTP server container based on Fedora",
  "tag": "latest",
  "copyOperations": [
    {
      "source": "./config/httpd.conf",
      "destination": "/etc/httpd/conf/httpd.conf",
      "type": "file"
    },
    {
      "source": "./www",
      "destination": "/var/www/html",
      "type": "directory",
      "recursive": true
    }
  ]
}
```

### Example 2: Container with Pre-Build Script Execution

```json
{
  "name": "chgray123/app-server",
  "dockerfile": "Dockerfile.app-server",
  "description": "Application server with generated configuration files",
  "tag": "latest",
  "preBuildScripts": [
    "./scripts/generate-config.sh",
    "./scripts/compile-assets.sh"
  ],
  "copyOperations": [
    {
      "source": "./generated/config.json",
      "destination": "/etc/app/config.json",
      "type": "file"
    },
    {
      "source": "./build/assets",
      "destination": "/var/www/assets",
      "type": "directory",
      "recursive": true
    }
  ]
}
```

## Pre-Build Scripts Implementation

The `preBuildScripts` array is an optional field that defines scripts to execute before the container construction begins. These scripts are executed in order on the host machine and are intended to generate files that will be needed during the build process.

### Purpose and Use Cases

Pre-build scripts are designed for:
- Generating configuration files dynamically
- Compiling or transpiling source code
- Processing templates
- Creating build artifacts
- Fetching or preparing data files

**Important**: If you only need to copy existing files into the container, use `copyOperations` instead. Pre-build scripts should only be used when files need to be generated or transformed before copying.

### Execution Order

1. All scripts in `preBuildScripts` are executed sequentially in the order they appear
2. Each script must complete successfully before the next one runs
3. After all scripts complete, `copyOperations` are processed
4. Finally, the Docker container is built

### Script Requirements

- Script paths are relative to the container directory
- Scripts must be executable (chmod +x)
- Scripts should handle their own error checking
- If any script exits with a non-zero status, the build process should halt

### Example

```json
{
  "preBuildScripts": [
    "./scripts/generate-config.sh",
    "./scripts/compile-assets.sh"
  ]
}
```

This configuration will:
1. Execute `./scripts/generate-config.sh`
2. Wait for completion
3. Execute `./scripts/compile-assets.sh`
4. Wait for completion
5. Proceed with copy operations and container build

## Copy Operations Implementation

The `copyOperations` array defines files and directories to be copied into the container during the build process. Each operation translates to a `COPY` instruction in the Dockerfile.

There are exactly two types of copy operations supported:
1. **file** - Copies a single file
2. **directory** - Copies an entire directory tree

### File Copy Operation

Copies a single file from the source to the destination:

```json
{
  "source": "./config/app.conf",
  "destination": "/etc/app/app.conf",
  "type": "file"
}
```

Generates Dockerfile instruction:
```dockerfile
COPY ./config/app.conf /etc/app/app.conf
```

### Directory Copy Operation

Copies an entire directory tree:

```json
{
  "source": "./data",
  "destination": "/var/lib/app/data",
  "type": "directory",
  "recursive": true
}
```

Generates Dockerfile instruction:
```dockerfile
COPY ./data /var/lib/app/data
```

## Validation Rules

1. **name**: May include repository prefix (e.g., "httpd" or "chgray123/httpd"). Must be alphanumeric with optional hyphens/underscores/dots/slashes
2. **dockerfile**: Must match pattern `Dockerfile.<name>`
3. **tag**: Required, typically "latest" or semantic version (e.g., "1.0.0")
4. **preBuildScripts**: Optional array of script paths. Each path must be relative to the container directory
5. **copyOperations.source**: Must be a valid relative path
6. **copyOperations.destination**: Must be an absolute path starting with `/`
7. **copyOperations.type**: Must be either "file" or "directory"

## Notes

- All source paths in `copyOperations` are relative to the container directory
- All script paths in `preBuildScripts` are relative to the container directory
- Pre-build scripts execute before copy operations
- Scripts are executed sequentially in the order defined in the `preBuildScripts` array
- The `copyOperations` array is processed in order after all scripts complete
- The configuration file must be valid JSON (no trailing commas, proper escaping)
- Use `preBuildScripts` for generating files; use `copyOperations` for copying existing files
