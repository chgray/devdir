#!/bin/bash

# GNOME Configuration Script
# Combines all GNOME settings, sorted and organized by category
# Works on both Ubuntu and Fedora distributions

# Check for required command line argument
if [ $# -eq 0 ]; then
    echo "Usage: $0 --ubuntu | --fedora"
    echo "  --ubuntu : Configure for Ubuntu"
    echo "  --fedora : Configure for Fedora"
    exit 1
fi

# Parse command line argument
DISTRO=""
case "$1" in
    --ubuntu)
        DISTRO="ubuntu"
        echo "Configuring for Ubuntu..."
        ;;
    --fedora)
        DISTRO="fedora"
        echo "Configuring for Fedora..."
        ;;
    *)
        echo "Error: Invalid argument '$1'"
        echo "Usage: $0 --ubuntu | --fedora"
        echo "  --ubuntu : Configure for Ubuntu"
        echo "  --fedora : Configure for Fedora"
        exit 1
        ;;
esac

# Backup current settings before making changes
echo "Backing up current GNOME settings..."
for schema in $(gsettings list-schemas); do gsettings list-recursively $schema
  done > gnome-settings-backup-$(date +%Y%m%d-%H%M%S).txt

# Install required extensions
echo "Installing GNOME Shell extension preferences..."
if [[ "$DISTRO" == "ubuntu" ]]; then
    sudo apt install -y gnome-shell-extension-prefs
elif [[ "$DISTRO" == "fedora" ]]; then
    sudo dnf install -y gnome-extensions-app gnome-shell-extension-common
fi

find_extension_schema_dir() {
    local uuid="$1"
    local schema="$2"
    local dir

    for dir in \
        "$HOME/.local/share/gnome-shell/extensions/$uuid/schemas" \
        "/usr/share/gnome-shell/extensions/$uuid/schemas"; do
        if [[ -f "$dir/gschemas.compiled" ]] && \
           GSETTINGS_SCHEMA_DIR="$dir" gsettings list-schemas | grep -qx "$schema"; then
            printf '%s\n' "$dir"
            return 0
        fi
    done

    return 1
}

set_extension_setting() {
    local schema_dir="$1"
    local schema="$2"
    local key="$3"
    local value="$4"

    GSETTINGS_SCHEMA_DIR="$schema_dir" gsettings set "$schema" "$key" "$value"
}

# ========================================
# Dash to Dock Extension Settings
# ========================================
dash_to_dock_schema="org.gnome.shell.extensions.dash-to-dock"
dash_to_dock_uuid="dash-to-dock@micxgx.gmail.com"
dash_to_dock_schema_dir="$(find_extension_schema_dir "$dash_to_dock_uuid" "$dash_to_dock_schema")"

if [[ -z "$dash_to_dock_schema_dir" ]]; then
    echo "Dash to Dock schema not found. Install/enable $dash_to_dock_uuid before applying dock settings." >&2
else
    gnome-extensions enable "$dash_to_dock_uuid" 2>/dev/null || true
    # Set dock icon size to 36 pixels
    set_extension_setting "$dash_to_dock_schema_dir" "$dash_to_dock_schema" dash-max-icon-size 36
    # Keep dock fixed in position (don't auto-hide)
    set_extension_setting "$dash_to_dock_schema_dir" "$dash_to_dock_schema" dock-fixed true
    # Don't extend dock to full height of screen
    set_extension_setting "$dash_to_dock_schema_dir" "$dash_to_dock_schema" extend-height false
    # Show different apps on each workspace
    set_extension_setting "$dash_to_dock_schema_dir" "$dash_to_dock_schema" isolate-workspaces true
    # Hide trash icon from dock
    set_extension_setting "$dash_to_dock_schema_dir" "$dash_to_dock_schema" show-trash false
fi

# ========================================
# Desktop and Peripherals Settings
# ========================================
# Enable natural scrolling for touchpad (reverse scroll direction)
gsettings set org.gnome.desktop.peripherals.touchpad natural-scroll true

# ========================================
# Window Management Settings
# ========================================
# Window title bar button layout: app menu on left, minimize/maximize/close on right
gsettings set org.gnome.desktop.wm.preferences button-layout appmenu:minimize,maximize,close

# ========================================
# Keyboard Shortcuts - Application Switching
# ========================================
# Disable default application switching (groups windows by app)
gsettings set org.gnome.desktop.wm.keybindings switch-applications "[]"
gsettings set org.gnome.desktop.wm.keybindings switch-applications-backward "[]"
# Enable window switching (cycles through individual windows)
gsettings set org.gnome.desktop.wm.keybindings switch-windows "['<Alt>Tab', '<Super>Tab']"
gsettings set org.gnome.desktop.wm.keybindings switch-windows-backward "['<Alt><Shift>Tab', '<Super><Shift>Tab']"

# ========================================
# Keyboard Shortcuts - Workspace Navigation
# ========================================
# Direct workspace switching with Super+number keys
#gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-1 "['<Super>1']"
#gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-2 "['<Super>2']"
#gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-3 "['<Super>3']"
#gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-4 "['<Super>4']"

# Disabled workspace navigation settings (kept for reference)
#gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-up "['<Primary><Super>Up']"
#gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-down "['<Primary><Super>Down']"
#gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-left "['<Primary><Super>Up']"
#gsettings set org.gnome.desktop.wm.keybindings switch-to-workspace-right "['<Primary><Super>Down']"

# ========================================
# Keyboard Shortcuts - Dialogs
# ========================================
# Disable panel run dialog (Alt+F2 command dialog)
gsettings set org.gnome.desktop.wm.keybindings panel-run-dialog "[]"
# Disable window close shortcut (Alt+F4)
gsettings set org.gnome.desktop.wm.keybindings close "[]"

# ========================================
# Media Keys and Screenshots
# ========================================
# Set screenshot area selection shortcut to Shift+Super+S (like Windows)
#gsettings set org.gnome.settings-daemon.plugins.media-keys area-screenshot-clip "['<Shift><Super>s']"

# ========================================
# Shell Settings
# ========================================
# Show only current workspace apps in app switcher
gsettings set org.gnome.shell.app-switcher current-workspace-only true


gsettings set org.gnome.desktop.wm.keybindings unmaximize "['<Super>Down']"
gsettings set org.gnome.desktop.wm.keybindings cycle-group "[]"
