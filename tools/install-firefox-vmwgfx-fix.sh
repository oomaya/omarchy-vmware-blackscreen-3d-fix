#!/bin/sh
set -eu

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
SRC="$SCRIPT_DIR/ff-vmwgfx-egl-fix.c"
LIB_DIR="$HOME/.local/lib/firefox-vmwgfx"
BIN_DIR="$HOME/.local/bin"
SHIM_SO="$LIB_DIR/libff-vmwgfx-egl-fix.so"
WRAPPER="$BIN_DIR/firefox"

if [ ! -f "$SRC" ]; then
  echo "error: missing source $SRC" >&2
  exit 1
fi

TMP_SO=$(mktemp)
TMP_WRAPPER=$(mktemp)
trap 'rm -f "$TMP_SO" "$TMP_WRAPPER"' EXIT INT TERM

gcc -shared -fPIC -O2 -Wall -Wextra -Werror "$SRC" -o "$TMP_SO" -ldl
install -Dm644 "$SRC" "$LIB_DIR/ff-vmwgfx-egl-fix.c"
install -Dm755 "$TMP_SO" "$SHIM_SO"

cat > "$TMP_WRAPPER" <<'EOF'
#!/bin/sh
set -eu

SHIM="$HOME/.local/lib/firefox-vmwgfx/libff-vmwgfx-egl-fix.so"
if command -v systemd-detect-virt >/dev/null 2>&1; then
  if [ "$(systemd-detect-virt 2>/dev/null || true)" = "vmware" ] && [ -f "$SHIM" ]; then
    if [ -n "${LD_PRELOAD:-}" ]; then
      export LD_PRELOAD="$SHIM:$LD_PRELOAD"
    else
      export LD_PRELOAD="$SHIM"
    fi
  fi
fi

exec /usr/bin/firefox "$@"
EOF

install -Dm755 "$TMP_WRAPPER" "$WRAPPER"
echo "Installed Firefox VMware EGL shim: $SHIM_SO"
echo "Installed conditional wrapper:     $WRAPPER"
echo "Ensure your active Firefox profile user.js sets:"
echo '  user_pref("gfx.webrender.all", true);'
echo '  user_pref("webgl.force-enabled", true);'
echo '  user_pref("media.hardware-video-decoding.enabled", false);'
echo '  user_pref("widget.wayland.vsync.enabled", true);'
