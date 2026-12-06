#!/bin/sh
# Idempotently install or verify VMware Workstation Pro (SVGA3D / vmwgfx)
# GPU acceleration flags for Google Chrome on Omarchy / Arch Linux.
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

if [ ! -f "$SRC_CONF" ]; then
    printf 'error: missing template: %s\n' "$SRC_CONF" >&2
    exit 1
fi

if [ "$FORCE" -ne 1 ] && ! is_vmware_guest; then
    printf ':: [chrome-vmware-gpu] Non-VMware host detected; skipping to protect bare-metal VA-API/GPU settings (use --force to override).\n'
    exit 0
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
