#!/bin/sh
# Idempotently install or verify VMware Workstation Pro (SVGA3D / vmwgfx)
# GPU acceleration flags for Google Chrome on Wayland (Omarchy / Arch Linux).
#
# Usage:
#   setup-chrome-vmware-gpu.sh [--check] [--force]
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
REPO_ROOT=$(CDPATH='' cd -- "$SCRIPT_DIR/.." && pwd)
SRC_CONF="$REPO_ROOT/configs/chrome-flags-vmware.conf"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
TARGET_CONF="$CONFIG_HOME/chrome-flags.conf"

MODE="apply"
FORCE=0

for arg in "$@"; do
    case "$arg" in
        --check) MODE="check" ;;
        --force) FORCE=1 ;;
        -h|--help)
            printf 'Usage: %s [--check] [--force]\n' "$(basename -- "$0")"
            exit 0
            ;;
        *)
            printf 'error: unknown option: %s\n' "$arg" >&2
            exit 2
            ;;
    esac
done

is_vmware_guest() {
    if command -v systemd-detect-virt >/dev/null 2>&1; then
        if [ "$(systemd-detect-virt 2>/dev/null || true)" = "vmware" ]; then
            return 0
        fi
    fi

    for dev in /sys/bus/pci/devices/*; do
        [ -r "$dev/vendor" ] || continue
        [ -r "$dev/device" ] || continue
        if [ "$(cat "$dev/vendor" 2>/dev/null || true)" = "0x15ad" ] &&
           [ "$(cat "$dev/device" 2>/dev/null || true)" = "0x0405" ]; then
            return 0
        fi
    done

    return 1
}

is_wayland_node() {
    # 1. Explicit Wayland session environment
    if [ "${XDG_SESSION_TYPE:-}" = "wayland" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; then
        return 0
    fi

    # 2. Active Wayland display socket (works over non-interactive SSH fleet-sync)
    runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    for sock in "$runtime_dir"/wayland-[0-9]*; do
        if [ -S "$sock" ]; then
            return 0
        fi
    done

    # 3. Running Wayland compositor process
    if command -v pgrep >/dev/null 2>&1; then
        if pgrep -x 'Hyprland|niri|sway|kwin_wayland|gnome-shell' >/dev/null 2>&1; then
            return 0
        fi
    fi

    # 4. Persisted dotfiles profile (omarchy = Hyprland Wayland)
    profile_file="$CONFIG_HOME/dotfiles/profile"
    if [ -r "$profile_file" ]; then
        node_profile=$(tr -d '[:space:]' < "$profile_file" 2>/dev/null || true)
        if [ "$node_profile" = "omarchy" ]; then
            return 0
        fi
        if [ "$node_profile" = "minimal" ]; then
            return 1
        fi
    fi

    # 5. Installed Wayland session descriptors (fallback for idle/logged-out VM)
    for sess in /usr/share/wayland-sessions/*.desktop; do
        if [ -f "$sess" ]; then
            return 0
        fi
    done

    return 1
}

if [ ! -f "$SRC_CONF" ]; then
    printf 'error: missing template: %s\n' "$SRC_CONF" >&2
    exit 1
fi

if [ "$FORCE" -ne 1 ]; then
    if ! is_vmware_guest; then
        printf ':: [chrome-vmware-gpu] Non-VMware host detected; skipping to protect bare-metal VA-API/GPU settings (use --force to override).\n'
        exit 0
    fi

    if ! is_wayland_node; then
        printf ':: [chrome-vmware-gpu] Non-Wayland node detected; skipping VMware Wayland Chrome optimization (use --force to override).\n'
        exit 0
    fi

    if ! command -v google-chrome-stable >/dev/null 2>&1 && ! command -v google-chrome >/dev/null 2>&1; then
        printf ':: [chrome-vmware-gpu] Google Chrome not installed; skipping.\n'
        exit 0
    fi
fi

if [ "$MODE" = "check" ]; then
    if [ -f "$TARGET_CONF" ] && cmp -s "$SRC_CONF" "$TARGET_CONF"; then
        printf ':: [chrome-vmware-gpu] OK: %s matches VMware SVGA3D template.\n' "$TARGET_CONF"
        exit 0
    fi
    printf ':: [chrome-vmware-gpu] DRIFT: %s is missing or differs from %s\n' "$TARGET_CONF" "$SRC_CONF" >&2
    exit 1
fi

if [ -f "$TARGET_CONF" ] && cmp -s "$SRC_CONF" "$TARGET_CONF"; then
    printf ':: [chrome-vmware-gpu] Already up to date: %s\n' "$TARGET_CONF"
    exit 0
fi

mkdir -p "$CONFIG_HOME"
if [ -e "$TARGET_CONF" ] || [ -L "$TARGET_CONF" ]; then
    BACKUP_PATH="${TARGET_CONF}.bak.$(date +%Y%m%d%H%M%S)"
    cp -L "$TARGET_CONF" "$BACKUP_PATH"
    printf ':: [chrome-vmware-gpu] Backed up existing config to %s\n' "$BACKUP_PATH"
fi

install -Dm644 "$SRC_CONF" "$TARGET_CONF"
printf ':: [chrome-vmware-gpu] Installed VMware SVGA3D Chrome flags to %s\n' "$TARGET_CONF"
