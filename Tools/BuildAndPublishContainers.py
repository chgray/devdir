#!/usr/bin/env python3
"""
BuildAndPublishContainers.py

Builds and publishes UTILITY_CONTAINER instances based on JSON configuration files
that follow the Utility Container Specification.

This program reads a JSON configuration file, executes pre-build scripts, processes
copy operations, builds Docker containers, and optionally publishes them to a
container registry.

Build Process Order:
1. Execute pre-build scripts (if defined) - for generating files
2. Process copy operations - for copying files into the build context
3. Build the Docker container
4. Optionally publish to a registry
"""

import argparse
import json
import os
import sys
import subprocess
import shutil
from pathlib import Path
from typing import Dict, List, Any, Optional


# ANSI color codes for terminal output
class Colors:
    RED = '\033[0;31m'
    GREEN = '\033[0;32m'
    YELLOW = '\033[1;33m'
    BLUE = '\033[0;34m'
    NC = '\033[0m'  # No Color


def print_info(message: str) -> None:
    """Print informational message in green."""
    print(f"{Colors.GREEN}[INFO]{Colors.NC} {message}", flush=True)


def print_error(message: str) -> None:
    """Print error message in red."""
    print(f"{Colors.RED}[ERROR]{Colors.NC} {message}", file=sys.stderr, flush=True)


def print_warning(message: str) -> None:
    """Print warning message in yellow."""
    print(f"{Colors.YELLOW}[WARNING]{Colors.NC} {message}", flush=True)


def print_success(message: str) -> None:
    """Print success message in green."""
    print(f"{Colors.GREEN}[SUCCESS]{Colors.NC} {message}", flush=True)


def print_command(cmd: List[str]) -> None:
    """Print a command in a clean, readable format."""
    cmd_str = ' '.join(cmd)
    print(f"{Colors.YELLOW}[COMMAND]{Colors.NC} {cmd_str}", flush=True)


def validate_json_config(config: Dict[str, Any]) -> bool:
    """
    Validate that the JSON configuration contains all required fields
    according to the Utility Container Specification.

    Args:
        config: Parsed JSON configuration dictionary

    Returns:
        True if valid, False otherwise
    """
    required_fields = ['name', 'tag', 'dockerfile']

    for field in required_fields:
        if field not in config:
            print_error(f"Missing required field in JSON config: {field}")
            return False

    # Validate name format (alphanumeric with optional hyphens/underscores)
    name = config['name']
    if not name.replace('/', '').replace('-', '').replace('_', '').replace('.', '').isalnum():
        print_error(f"Invalid container name: {name}. Must be alphanumeric with optional hyphens/underscores/dots")
        return False

    # Validate dockerfile naming convention
    dockerfile = config['dockerfile']
    if not dockerfile.startswith('Dockerfile.'):
        print_error(f"Invalid dockerfile name: {dockerfile}. Must follow pattern 'Dockerfile.<name>'")
        return False

    # Validate preBuildScripts if present
    if 'preBuildScripts' in config:
        if not isinstance(config['preBuildScripts'], list):
            print_error("preBuildScripts must be an array")
            return False

        for i, script in enumerate(config['preBuildScripts']):
            if not isinstance(script, str):
                print_error(f"preBuildScript {i} must be a string")
                return False

    # Validate copyOperations if present
    if 'copyOperations' in config:
        if not isinstance(config['copyOperations'], list):
            print_error("copyOperations must be an array")
            return False

        for i, op in enumerate(config['copyOperations']):
            if 'source' not in op or 'destination' not in op or 'type' not in op:
                print_error(f"Copy operation {i} missing required fields (source, destination, type)")
                return False

            if op['type'] not in ['file', 'directory']:
                print_error(f"Copy operation {i} has invalid type: {op['type']}. Must be 'file' or 'directory'")
                return False

            if not op['destination'].startswith('/'):
                print_error(f"Copy operation {i} destination must be absolute path: {op['destination']}")
                return False

    return True


def read_config(spec_file: Path) -> Optional[Dict[str, Any]]:
    """
    Read and parse the JSON configuration file.

    Args:
        spec_file: Path to the JSON configuration file

    Returns:
        Parsed configuration dictionary or None if error
    """
    if not spec_file.exists():
        print_error(f"Specification file not found: {spec_file}")
        return None

    try:
        with open(spec_file, 'r') as f:
            config = json.load(f)

        if not validate_json_config(config):
            return None

        return config

    except json.JSONDecodeError as e:
        print_error(f"Invalid JSON in {spec_file}: {e}")
        return None
    except Exception as e:
        print_error(f"Error reading config file: {e}")
        return None


def execute_prebuild_scripts(config: Dict[str, Any], container_dir: Path) -> bool:
    """
    Execute pre-build scripts defined in the JSON config.
    Scripts are executed sequentially in the order they appear in the array.

    Args:
        config: Parsed JSON configuration
        container_dir: Directory containing the container files

    Returns:
        True if successful, False otherwise
    """
    if 'preBuildScripts' not in config or not config['preBuildScripts']:
        print_info("No pre-build scripts to execute")
        return True

    scripts = config['preBuildScripts']
    print_info(f"Executing {len(scripts)} pre-build script(s)")

    for i, script in enumerate(scripts):
        # Parse script command and arguments
        script_parts = script.split()
        if not script_parts:
            print_error(f"Pre-build script {i} is empty")
            return False

        script_executable = script_parts[0]
        script_args = script_parts[1:] if len(script_parts) > 1 else []

        # Resolve script path (relative to container directory)
        script_path = (container_dir / script_executable).resolve()

        if not script_path.exists():
            print_error(f"Pre-build script {i} not found: {script_path}")
            return False

        if not os.access(script_path, os.X_OK):
            print_warning(f"Pre-build script {i} is not executable: {script_path}")
            print_warning(f"Attempting to make it executable...")
            try:
                script_path.chmod(script_path.stat().st_mode | 0o111)
            except Exception as e:
                print_error(f"Failed to make script executable: {e}")
                return False

        print_info(f"Running pre-build script [{i+1}/{len(scripts)}]: {script}")

        try:
            # Build command with script path and arguments
            cmd = [str(script_path)] + script_args
            result = subprocess.run(
                cmd,
                cwd=container_dir,
                check=True,
                capture_output=False
            )

            print_success(f"Pre-build script [{i+1}/{len(scripts)}] completed successfully")

        except subprocess.CalledProcessError as e:
            print_error(f"Pre-build script [{i+1}/{len(scripts)}] failed with exit code {e.returncode}")
            print_error(f"Script: {script}")
            return False
        except Exception as e:
            print_error(f"Unexpected error executing pre-build script [{i+1}/{len(scripts)}]: {e}")
            return False

    print_success(f"All {len(scripts)} pre-build script(s) completed successfully")
    return True


def process_copy_operations(config: Dict[str, Any], container_dir: Path) -> bool:
    """
    Process copy operations defined in the JSON config.
    Copies files/directories to a _tmp directory in preparation for Docker build.

    Args:
        config: Parsed JSON configuration
        container_dir: Directory containing the container files

    Returns:
        True if successful, False otherwise
    """
    if 'copyOperations' not in config or not config['copyOperations']:
        print_info("No copy operations to process")
        return True

    # Create _tmp directory
    tmp_dir = container_dir / '_tmp'
    if tmp_dir.exists():
        print_warning(f"Removing existing _tmp directory: {tmp_dir}")
        shutil.rmtree(tmp_dir)

    tmp_dir.mkdir(exist_ok=True)
    print_info(f"Created temporary directory: {tmp_dir}")

    # Process each copy operation
    for i, operation in enumerate(config['copyOperations']):
        source = operation['source']
        dest = operation['destination']
        op_type = operation['type']

        # Resolve source path (relative to container directory)
        source_path = container_dir / source

        if not source_path.exists():
            print_error(f"Copy operation {i}: Source not found: {source_path}")
            return False

        # Create destination in _tmp directory
        # Strip leading slash from destination to make it relative
        relative_dest = dest.lstrip('/')
        dest_path = tmp_dir / relative_dest

        # Create parent directories for destination
        dest_path.parent.mkdir(parents=True, exist_ok=True)

        try:
            if op_type == 'file':
                if source_path.is_file():
                    print_info(f"Copying file: {source} -> _tmp/{relative_dest}")
                    shutil.copy2(source_path, dest_path)
                else:
                    print_error(f"Copy operation {i}: Source is not a file: {source_path}")
                    return False

            elif op_type == 'directory':
                recursive = operation.get('recursive', True)
                if source_path.is_dir():
                    print_info(f"Copying directory: {source} -> _tmp/{relative_dest} (recursive={recursive})")
                    if dest_path.exists():
                        shutil.rmtree(dest_path)
                    shutil.copytree(source_path, dest_path)
                else:
                    print_error(f"Copy operation {i}: Source is not a directory: {source_path}")
                    return False

        except Exception as e:
            print_error(f"Copy operation {i} failed: {e}")
            return False

    print_success("All copy operations completed successfully")
    return True


def build_container(config: Dict[str, Any], container_dir: Path, repository: Optional[str] = None) -> bool:
    """
    Build a Docker container based on the JSON configuration.

    Args:
        config: Parsed JSON configuration
        container_dir: Directory containing the container files
        repository: Optional repository prefix for the image name

    Returns:
        True if successful, False otherwise
    """
    dockerfile = config['dockerfile']
    name = config['name']
    tag = config['tag']

    # Construct image name with optional repository prefix
    if repository:
        image_name = f"{repository}/{name}:{tag}"
    else:
        image_name = f"{name}:{tag}"

    dockerfile_path = container_dir / dockerfile

    if not dockerfile_path.exists():
        print_error(f"Dockerfile not found: {dockerfile_path}")
        return False

    print_info(f"Building container: {image_name} from {dockerfile}")

    # Build Docker command
    # Note: Using '.' as context since cwd is set to container_dir
    cmd = [
        'docker', 'build',
        '-f', dockerfile,
        '-t', image_name,
        '.'
    ]

    try:
        result = subprocess.run(
            cmd,
            cwd=container_dir,
            check=True,
            capture_output=False
        )

        print_success(f"Successfully built: {image_name} using :")
        print_command(cmd)
        return True

    except subprocess.CalledProcessError as e:
        print_error(f"Failed to build container: {image_name}")
        print_command(cmd)
        return False
    except Exception as e:
        print_error(f"Unexpected error during build: {e}")
        print_command(cmd)
        return False


def publish_container(config: Dict[str, Any], repository: Optional[str] = None) -> bool:
    """
    Publish a Docker container to a registry.

    Args:
        config: Parsed JSON configuration
        repository: Optional repository prefix for the image name

    Returns:
        True if successful, False otherwise
    """
    name = config['name']
    tag = config['tag']

    # Construct image name with optional repository prefix
    if repository:
        image_name = f"{repository}/{name}:{tag}"
    else:
        image_name = f"{name}:{tag}"

    print_info(f"Publishing container: {image_name}")

    cmd = ['docker', 'push', image_name]

    try:
        result = subprocess.run(
            cmd,
            check=True,
            capture_output=False
        )

        print_success(f"Successfully published: {image_name}")
        return True

    except subprocess.CalledProcessError as e:
        print_error(f"Failed to publish container: {image_name}")
        print_command(cmd)
        return False
    except Exception as e:
        print_error(f"Unexpected error during publish: {e}")
        print_command(cmd)
        return False


def cleanup_tmp_dir(container_dir: Path) -> None:
    """
    Clean up the _tmp directory after build.

    Args:
        container_dir: Directory containing the container files
    """
    tmp_dir = container_dir / '_tmp'
    if tmp_dir.exists():
        print_info(f"Cleaning up temporary directory: {tmp_dir}")
        shutil.rmtree(tmp_dir)


def find_spec_files(directory: Path) -> List[Path]:
    """
    Recursively find all UtilityConfig.*.json files in a directory.

    Args:
        directory: Directory to search

    Returns:
        List of paths to spec files found
    """
    if not directory.exists():
        print_error(f"Directory not found: {directory}")
        return []

    if not directory.is_dir():
        print_error(f"Path is not a directory: {directory}")
        return []

    print_info(f"Searching for UtilityConfig.*.json files in: {directory}")

    # Use glob to find all UtilityConfig.*.json files recursively
    spec_files = list(directory.rglob('UtilityConfig.*.json'))

    if not spec_files:
        print_warning(f"No UtilityConfig.*.json files found in: {directory}")
        return []

    print_info(f"Found {len(spec_files)} spec file(s)")
    for spec_file in spec_files:
        print_info(f"  - {spec_file}")

    return spec_files


def process_single_container(spec_file: Path, args: argparse.Namespace) -> bool:
    """
    Process a single container specification.

    Args:
        spec_file: Path to the JSON specification file
        args: Command-line arguments

    Returns:
        True if successful, False otherwise
    """
    # Read and validate configuration
    config = read_config(spec_file)

    if config is None:
        return False

    # Get container directory (directory containing the spec file)
    container_dir = spec_file.parent

    print_info(f"Container: {config['name']}:{config['tag']}")
    print_info(f"Container directory: {container_dir}")

    if config.get('description'):
        print_info(f"Description: {config['description']}")

    success = True

    # Build container
    if args.build:
        # Execute pre-build scripts first
        if not execute_prebuild_scripts(config, container_dir):
            print_error("Failed to execute pre-build scripts")
            return False

        # Process copy operations after scripts
        if not process_copy_operations(config, container_dir):
            print_error("Failed to process copy operations")
            return False

        # Build the container
        if not build_container(config, container_dir, args.repository):
            success = False

        # Clean up _tmp directory unless --no-cleanup specified
        if not args.no_cleanup:
            cleanup_tmp_dir(container_dir)

    # Publish container
    if args.publish and success:
        if not publish_container(config, args.repository):
            success = False

    return success


def main() -> int:
    """
    Main entry point for the program.

    Returns:
        Exit code (0 for success, 1 for error)
    """
    parser = argparse.ArgumentParser(
        description='Build and publish UTILITY_CONTAINER instances from JSON specifications',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  %(prog)s --spec_file ./Containers/httpd/UtilityConfig.httpd.json --build
  %(prog)s --spec_file ./Containers/httpd/UtilityConfig.httpd.json --build --publish
  %(prog)s --spec_file ./Containers/httpd/UtilityConfig.httpd.json --build --publish --repository myregistry.io/myuser
  %(prog)s --spec_file ./Containers/httpd/UtilityConfig.httpd.json --publish --repository docker.io/username
  %(prog)s --build_all ./Containers --build
  %(prog)s --build_all ./Containers --build --publish --repository myregistry.io/myuser

For more information, see ./Specs/UTILITY.CONTAINER.SPEC.md
        """
    )

    # Create mutually exclusive group for spec_file and build_all
    spec_group = parser.add_mutually_exclusive_group(required=True)

    spec_group.add_argument(
        '--spec_file',
        type=str,
        help='Path to the JSON specification file (UtilityConfig.<name>.json)'
    )

    spec_group.add_argument(
        '--build_all',
        type=str,
        help='Directory to recursively search for all UtilityConfig.*.json files'
    )

    parser.add_argument(
        '--build',
        action='store_true',
        help='Build the container'
    )

    parser.add_argument(
        '--publish',
        action='store_true',
        help='Publish the container to a registry'
    )

    parser.add_argument(
        '--repository',
        type=str,
        help='repository prefix for the image (e.g., docker.io/username or myregistry.io/myuser)'
    )

    parser.add_argument(
        '--no-cleanup',
        action='store_true',
        help='Do not clean up _tmp directory after build (useful for debugging)'
    )

    args = parser.parse_args()

    # Check if at least one action was specified
    if not args.build and not args.publish:
        print_error("No action specified. Use --build and/or --publish")
        parser.print_help()
        return 1

    # Handle --spec_file (single container)
    if args.spec_file:
        spec_file = Path(args.spec_file)
        success = process_single_container(spec_file, args)

        if success:
            print_success("Process completed successfully!")
            return 0
        else:
            print_error("Process completed with errors")
            return 1

    # Handle --build_all (multiple containers)
    elif args.build_all:
        build_all_dir = Path(args.build_all)
        spec_files = find_spec_files(build_all_dir)

        if not spec_files:
            print_error("No spec files found to process")
            return 1

        print_info(f"\nProcessing {len(spec_files)} container(s)...")
        print_info("=" * 80)

        # Track results
        successful = []
        failed = []

        for i, spec_file in enumerate(spec_files):
            print_info(f"\n[{i+1}/{len(spec_files)}] Processing: {spec_file}")
            print_info("-" * 80)

            if process_single_container(spec_file, args):
                successful.append(spec_file)
                print_success(f"[{i+1}/{len(spec_files)}] Completed: {spec_file.name}")
            else:
                failed.append(spec_file)
                print_error(f"[{i+1}/{len(spec_files)}] Failed: {spec_file.name}")

            print_info("=" * 80)

        # Print summary
        print_info(f"\nSummary:")
        print_success(f"  Successful: {len(successful)}/{len(spec_files)}")
        if successful:
            for spec_file in successful:
                print_success(f"    ✓ {spec_file.name}")

        if failed:
            print_error(f"  Failed: {len(failed)}/{len(spec_files)}")
            for spec_file in failed:
                print_error(f"    ✗ {spec_file.name}")
            return 1

        print_success("All containers processed successfully!")
        return 0


if __name__ == '__main__':
    sys.exit(main())
