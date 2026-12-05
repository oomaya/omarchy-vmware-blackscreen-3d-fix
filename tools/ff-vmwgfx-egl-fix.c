/*
 * ff-vmwgfx-egl-fix.c — Lightweight EGL client-extension filter for Firefox on VMware (vmwgfx/SVGA3D)
 *
 * Problem:
 *   On Mesa 26.3+ with vmwgfx, eglQueryDevicesEXT() exposes both Device #0 (vmwgfx/SVGA3D)
 *   and Device #1 (llvmpipe, EGL_MESA_device_software). When Firefox 161+ sees
 *   EGL_EXT_platform_device / EGL_EXT_device_enumeration in client extensions, its WebRender
 *   EGL setup calls eglGetPlatformDisplay(EGL_PLATFORM_DEVICE_EXT, Device #1), which exposes
 *   0 EGL_WINDOW_BIT configs and fails with:
 *     [GFX1-]: Failed to create EGLConfig for WebRender!
 *     [GFX1-]: Fallback WR to SW-WR
 *
 * Fix:
 *   Intercept dlsym("eglQueryString") and strip EGL_EXT_platform_device and
 *   EGL_EXT_device_enumeration from the client extension string (dpy == EGL_NO_DISPLAY).
 *   Firefox then uses EGL_PLATFORM_WAYLAND_KHR on vmwgfx/SVGA3D with Hardware WebRender.
 *
 * Build:
 *   gcc -shared -fPIC -O2 -Wall -Wextra -Werror ff-vmwgfx-egl-fix.c -o libff-vmwgfx-egl-fix.so -ldl
 */

#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdint.h>
#include <string.h>

typedef void *EGLDisplay;
typedef int32_t EGLint;

#define EGL_EXTENSIONS 0x3055

static void *(*real_dlsym)(void *, const char *) = NULL;
static const char *(*real_eglQueryString)(EGLDisplay, EGLint) = NULL;
static _Thread_local char filtered_exts[4096];

static void init_dlsym(void) {
    if (!real_dlsym) {
        real_dlsym = dlvsym(RTLD_NEXT, "dlsym", "GLIBC_2.34");
        if (!real_dlsym) {
            real_dlsym = dlvsym(RTLD_NEXT, "dlsym", "GLIBC_2.2.5");
        }
    }
}

static const char *my_eglQueryString(EGLDisplay dpy, EGLint name) {
    const char *s = real_eglQueryString(dpy, name);
    if (!dpy && name == EGL_EXTENSIONS && s) {
        char buf[4096];
        size_t slen = strlen(s);
        if (slen >= sizeof(buf)) {
            return s;
        }
        memcpy(buf, s, slen + 1);
        filtered_exts[0] = '\0';
        size_t out_len = 0;
        char *saveptr = NULL;
        for (char *tok = strtok_r(buf, " ", &saveptr); tok; tok = strtok_r(NULL, " ", &saveptr)) {
            if (strcmp(tok, "EGL_EXT_platform_device") == 0 ||
                strcmp(tok, "EGL_EXT_device_enumeration") == 0) {
                continue;
            }
            size_t tlen = strlen(tok);
            size_t need = (out_len ? 1 : 0) + tlen;
            if (out_len + need >= sizeof(filtered_exts)) {
                break;
            }
            if (out_len) {
                filtered_exts[out_len++] = ' ';
            }
            memcpy(filtered_exts + out_len, tok, tlen);
            out_len += tlen;
            filtered_exts[out_len] = '\0';
        }
        return filtered_exts;
    }
    return s;
}

void *dlsym(void *handle, const char *symbol) {
    init_dlsym();
    void *res = real_dlsym(handle, symbol);
    if (res && strcmp(symbol, "eglQueryString") == 0) {
        real_eglQueryString = (const char *(*)(EGLDisplay, EGLint))res;
        return (void *)my_eglQueryString;
    }
    return res;
}
