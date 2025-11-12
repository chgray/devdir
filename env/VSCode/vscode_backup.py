#!/usr/bin/env python3
"""
VSCode Settings Backup and Restore Tool

This script backs up and restores VSCode settings, keybindings, and extensions
across different operating systems (macOS, Linux, Windows).
"""

import argparse
import json
import os
import platform
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Optional


class VSCodeBackup:
    """Handles backup and restore operations for VSCode settings."""

    def __init__(self, backup_dir: Optional[str] = None):
        """
        Initialize the VSCode backup tool.

        Args:
            backup_dir: Directory where backups will be stored. Defaults to current directory.
        """
        self.backup_dir = Path(backup_dir) if backup_dir else Path.cwd()
        self.os_type = platform.system()
        self.vscode_dir = self._get_vscode_dir()

    def _get_vscode_dir(self) -> Path:
        """
        Get the VSCode user configuration directory based on the operating system.

        Returns:
            Path to VSCode configuration directory.
        """
        home = Path.home()

        if self.os_type == "Darwin":  # macOS
            return home / "Library" / "Application Support" / "Code" / "User"
        elif self.os_type == "Linux":
            return home / ".config" / "Code" / "User"
        elif self.os_type == "Windows":
            return home / "AppData" / "Roaming" / "Code" / "User"
        else:
            raise OSError(f"Unsupported operating system: {self.os_type}")

    def _get_extensions_list(self) -> list[str]:
        """
        Get list of installed VSCode extensions.

        Returns:
            List of extension IDs.
        """
        try:
            result = subprocess.run(
                ["code", "--list-extensions"],
                capture_output=True,
                text=True,
                check=True
            )
            return result.stdout.strip().split("\n") if result.stdout.strip() else []
        except subprocess.CalledProcessError as e:
            print(f"Warning: Failed to get extensions list: {e}")
            return []
        except FileNotFoundError:
            print("Warning: 'code' command not found in PATH. Extensions will not be backed up.")
            return []

    def _install_extensions(self, extensions: list[str]) -> None:
        """
        Install VSCode extensions from a list.

        Args:
            extensions: List of extension IDs to install.
        """
        if not extensions:
            print("No extensions to install.")
            return

        print(f"Installing {len(extensions)} extensions...")
        for ext in extensions:
            if ext:  # Skip empty lines
                try:
                    print(f"  Installing: {ext}")
                    subprocess.run(
                        ["code", "--install-extension", ext],
                        capture_output=True,
                        check=True
                    )
                except subprocess.CalledProcessError as e:
                    print(f"  Warning: Failed to install {ext}: {e}")
                except FileNotFoundError:
                    print("Error: 'code' command not found in PATH. Cannot install extensions.")
                    break

    def backup(self) -> None:
        """
        Backup VSCode settings, keybindings, and extensions to the backup directory.
        """
        print(f"Backing up VSCode settings from {self.vscode_dir}")
        print(f"Target directory: {self.backup_dir}")
        print(f"Detected OS: {self.os_type}")

        if not self.vscode_dir.exists():
            print(f"Error: VSCode directory not found at {self.vscode_dir}")
            sys.exit(1)

        # Create backup directory if it doesn't exist
        self.backup_dir.mkdir(parents=True, exist_ok=True)

        # Backup settings.json
        settings_src = self.vscode_dir / "settings.json"
        settings_dst = self.backup_dir / "settings.json"
        if settings_src.exists():
            shutil.copy2(settings_src, settings_dst)
            print(f"✓ Backed up: settings.json")
        else:
            print("⚠ Warning: settings.json not found")

        # Backup keybindings.json
        keybindings_src = self.vscode_dir / "keybindings.json"
        keybindings_dst = self.backup_dir / "keybindings.json"
        if keybindings_src.exists():
            shutil.copy2(keybindings_src, keybindings_dst)
            print(f"✓ Backed up: keybindings.json")
        else:
            print("⚠ Warning: keybindings.json not found")

        # Backup extensions list
        extensions = self._get_extensions_list()
        if extensions:
            extensions_file = self.backup_dir / "extensions.txt"
            with open(extensions_file, "w") as f:
                f.write("\n".join(extensions))
            print(f"✓ Backed up: {len(extensions)} extensions")
        else:
            print("⚠ Warning: No extensions found or 'code' command not available")

        print("\n✅ Backup completed successfully!")

    def restore(self) -> None:
        """
        Restore VSCode settings, keybindings, and extensions from the backup directory.
        """
        print(f"Restoring VSCode settings to {self.vscode_dir}")
        print(f"Source directory: {self.backup_dir}")
        print(f"Detected OS: {self.os_type}")

        if not self.backup_dir.exists():
            print(f"Error: Backup directory not found at {self.backup_dir}")
            sys.exit(1)
               # Create VSCode directory if it doesn't exist
        self.vscode_dir.mkdir(parents=True, exist_ok=True)

        # Restore settings.json
        settings_src = self.backup_dir / "settings.json"
        settings_dst = self.vscode_dir / "settings.json"
        if settings_src.exists():
            shutil.copy2(settings_src, settings_dst)
            print(f"✓ Restored: settings.json")
        else:
            print("⚠ Warning: settings.json not found in backup")

        # Restore keybindings.json
        keybindings_src = self.backup_dir / "keybindings.json"
        keybindings_dst = self.vscode_dir / "keybindings.json"
        if keybindings_src.exists():
            shutil.copy2(keybindings_src, keybindings_dst)
            print(f"✓ Restored: keybindings.json")
        else:
            print("⚠ Warning: keybindings.json not found in backup")

        # Restore extensions
        extensions_file = self.backup_dir / "extensions.txt"
        if extensions_file.exists():
            with open(extensions_file, "r") as f:
                extensions = [line.strip() for line in f if line.strip()]
            self._install_extensions(extensions)
            print(f"✓ Restored: extensions")
        else:
            print("⚠ Warning: extensions.txt not found in backup")

        print("\n✅ Restore completed successfully!")
        print("Please restart VSCode for all changes to take effect.")


def main():
    """Main entry point for the script."""
    parser = argparse.ArgumentParser(
        description="Backup and restore VSCode settings, keybindings, and extensions."
    )
    parser.add_argument(
        "--backup",
        action="store_true",
        help="Backup VSCode settings to the specified directory"
    )
    parser.add_argument(
        "--restore",
        action="store_true",
        help="Restore VSCode settings from the specified directory"
    )
    parser.add_argument(
        "--dir",
        type=str,
        default=None,
        help="Backup/restore directory (default: current directory)"
    )

    args = parser.parse_args()

    # Validate arguments
    if not args.backup and not args.restore:
        parser.error("Please specify either --backup or --restore")

    if args.backup and args.restore:
        parser.error("Cannot specify both --backup and --restore")

    # Create backup tool instance
    backup_tool = VSCodeBackup(backup_dir=args.dir)

    # Execute requested operation
    try:
        if args.backup:
            backup_tool.backup()
        elif args.restore:
            backup_tool.restore()
    except Exception as e:
        print(f"\n❌ Error: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()
