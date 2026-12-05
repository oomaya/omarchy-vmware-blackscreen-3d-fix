# Omarchy VMware Firefox Hardware Acceleration & Mouse/Cursor Fix Walkthrough

- **Date**: 2026-12-05
- **Environment**: `7.3.6-11-omarchy`, `vmwgfx` (DKMS `vmwgfx-workaround/1.0`), `mesa 1:26.3.1-3` (`SVGA3D`), `hyprland 0.57.2-12`, `firefox-bin 161.0.1-1` (`Virtual-1` `2558x1374@60Hz`)

---

## 1. Root Cause Summary

### A. Firefox Hardware Acceleration Failure (Two-Layer Block)
1. **Mozilla VM Blocklist (`GfxInfo.cpp`)**: `gfxtest glx -w` reports `VENDOR=VMware, Inc.`, `RENDERER=SVGA3D`, `DRI_DRIVER=vmwgfx` (`0x15ad:0x0405`), triggering `FEATURE_FAILURE_WEBRENDER_MESA_VM` / `FEATURE_FAILURE_WEBGL_MESA_VM` and forcing Software WebRender (`WaylandBuffer::CreateSHM()`).
2. **Firefox 161 + Mesa 26.3 `EGL_PLATFORM_DEVICE_EXT` Selection Bug**: Even with `gfx.webrender.all=true` and `gfx.blocklist.all=-1`, Firefox detects `EGL_EXT_platform_device` / `EGL_EXT_device_enumeration` and calls `eglGetPlatformDisplay(0x313f /* EGL_PLATFORM_DEVICE_EXT */, Device #1 /* llvmpipe */)` instead of `EGL_PLATFORM_WAYLAND_KHR` (`0x31d8`). That offscreen display exposes `0` `EGL_WINDOW_BIT` configs (`win_cfgs=0, pb_cfgs=105`), causing:
   ```text
   [GFX1-]: Failed to create EGLConfig for WebRender!
   [GFX1-]: Fallback WR to SW-WR
   ```

### B. Laggy & Erratic Mouse Cursor
1. **Primary**: Full-screen `2558x1374` (~14 MB RGBA/frame) SW-WR SHM uploads stall the SVGA3D FIFO and Hyprland's compositor render loop, which also draws the software cursor (`cursor:no_hardware_cursors = true`).
2. **Secondary (`hyprmod` split-brain + `VMMouse` absolute pointer conflict)**:
   - `hyprmod` wrote untracked `~/.config/hypr/hyprland-gui.lua` outside GNU Stow, leaving live `input:accel_profile` unset (host + guest double acceleration on top of `sensitivity = 0.35`).
   - `cursor:warp_on_change_workspace = 1` and `cursor:no_warps = false` fought VMware's `VirtualPS/2 VMware VMMouse` (`ABS=3` absolute pointer), causing cursor snap-back jumps.

---

## 2. Applied Changes

| Component | Path | Summary |
|---|---|---|
| Firefox VMware EGL Shim | `tools/ff-vmwgfx-egl-fix.c` → `$HOME/.local/lib/firefox-vmwgfx/libff-vmwgfx-egl-fix.so` | Thread-safe `dlsym("eglQueryString")` shim stripping `EGL_EXT_platform_device` and `EGL_EXT_device_enumeration` from client extensions (`dpy == EGL_NO_DISPLAY`). |
| Conditional Launcher Wrapper | `tools/install-firefox-vmwgfx-fix.sh` → `$HOME/.local/bin/firefox` | POSIX `sh` (`set -eu`) wrapper injecting `LD_PRELOAD` only when `systemd-detect-virt == vmware`. |
| Firefox Profile Overrides | `$XDG_CONFIG_HOME/mozilla/firefox/<profile>/user.js` | `gfx.webrender.all=true`, `webgl.force-enabled=true`, `media.hardware-video-decoding.enabled=false`, `widget.wayland.vsync.enabled=true`. |
| Hyprland VMware Input/Cursor | `dotfiles/hyprland/.config/hypr/hyprland.lua` (`if virt_env == "vmware"`) | Added `cursor.enable_hyprcursor=false`, `cursor.no_warps=true`, `cursor.warp_on_change_workspace=0`, `input.accel_profile="flat"`, `input.sensitivity=0.35` (moved out of global `input.lua`). |
| `hyprmod` Cleanup | `$XDG_CONFIG_HOME/hypr/` | Removed untracked `hyprland-gui.lua*`, `hyprland.lua.bak.*`, and `hyprmod/` directory; package removed via `sudo pacman -Rns hyprmod`. |

---

## 3. Live Verification Evidence

### Firefox Hardware WebRender (`SVGA3D` via native Wayland EGL)
```text
ApplyEGLWindowSize count: 11   (Before: 0 — SW-WR)
CreateSHM count:          0    (Before: 14 MB SHM/frame)
GFX1 error count:         0    (Before: Failed to create EGLConfig for WebRender!)
SW-WR fallback count:     0    (Before: Fallback WR to SW-WR)
```

### Hyprland Runtime Options (`hyprctl reload` → `ok`, `hyprctl configerrors` → empty)
```text
cursor:no_hardware_cursors      = 1     (set: true)
cursor:enable_hyprcursor        = false (set: true)
cursor:no_warps                 = true  (set: true)
cursor:warp_on_change_workspace = 0     (set: true)
input:accel_profile             = flat  (set: true)
input:sensitivity               = 0.35  (set: true)
```

---

## 4. Known Limits
- **VA-API & Vulkan**: Not supported by `vmwgfx` (`gfxtest vaapi` / `gfxtest vulkan` confirm unsupported); Hardware WebRender and WebGL are accelerated via `SVGA3D` OpenGL 4.3 / ES 3.1.
- **`vmwgfx-workaround` DKMS §11.6**: Steady-state Wayland EGL swapchain reuses a fixed 2–4 `wl_buffer` ring; monitor long-running multi-day sessions if heavy window resizing/popup creation occurs.
