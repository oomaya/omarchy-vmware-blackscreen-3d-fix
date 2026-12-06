# VMware Workstation Pro 환경 Google Chrome GPU 가속 진단 및 최적화 보고서

- **작성일**: 2026-12-06
- **대상 환경**: Omarchy Linux (`7.3.6-11-omarchy`), Hyprland Wayland (`OZONE_PLATFORM=wayland`, `AQ_NO_MODIFIERS=1`), VMware Workstation Pro (`VMware SVGA II Adapter [15ad:0405]`, patched `vmwgfx` DKMS)
- **그래픽 스택**: Mesa `26.3.1-arch1.3` (`SVGA3D; build: RELEASE; LLVM;`, OpenGL 4.3 Core / OpenGL ES 3.1)
- **브라우저**: Google Chrome `158.0.8127.107` (`/usr/bin/google-chrome-stable`)
- **적용 파일**: `~/.config/chrome-flags.conf`

---

## 1. 사전 진단 결과 (Baseline — 최적화 전)

> [!WARNING]
> **결론: 최적화 전 Google Chrome의 GPU 가속은 완전히 비활성화(100% CPU 소프트웨어 렌더링) 상태였습니다.**

VM 호스트의 3D 가속(`vmwgfx` + Mesa `SVGA3D`)과 Chromium의 ANGLE OpenGL 백엔드 자체는 57.9ms 만에 크래시 없이 정상 초기화되었으나, 다음 두 가지 원인으로 인해 실제 렌더링 가속이 차단되어 있었습니다.

1. **Chromium GPU Blocklist 차단 (`vendorId: 0x15ad`)**:
   - Chromium 내장 `software_rendering_list.json`이 Linux VMware SVGA3D(`vendorId: 5549`, `deviceId: 1029`)를 기본 차단하여 `2d_canvas`, `gpu_compositing`, `opengl`, `rasterization`, `webgl`을 전부 `disabled_software` / `disabled_off`로 강제 폴백하고 있었습니다.
   - `skiaBackendType`이 `"None"`이었으며, 실제 `canvas.getContext('webgl2')` 프로브 결과도 **`ok: false`**(WebGL 컨텍스트 생성 불가)였습니다.
2. **VMware 미지원 베어메탈 VA-API 플래그 잔존**:
   - 기존 `~/.config/chrome-flags.conf`에 Omarchy 기본 Intel/AMD용 `AcceleratedVideoDecodeLinuxGL`, `AcceleratedVideoDecodeLinuxZeroCopyGL`, `AcceleratedVideoEncoder` 플래그가 포함되어 있었으며, VMware SVGA3D에는 `libva` 하드웨어 비디오 드라이버가 없어 실행 시마다 `vaInitialize failed: unknown libva error` 오류가 발생했습니다.

---

## 2. VMware Workstation Pro 최적화 계획

| 항목 | 설계 방침 | 근거 (VMware SVGA3D / `vmwgfx` 특성) |
| :--- | :--- | :--- |
| **GPU Blocklist 해제** | `--ignore-gpu-blocklist` 추가 | 정상 동작하는 Mesa `SVGA3D` (`OpenGL ES 3.1`, 8x MSAA)에 대한 Chromium의 일괄 소프트웨어 폴백 차단 해제 |
| **ANGLE OpenGL 고정** | `--use-gl=angle`, `--use-angle=gl` 추가 | SwiftShader(CPU) 폴백 방지 및 SVGA3D에서 검증된 `egl-angle(opengl)` 경로 고정 |
| **GPU 래스터화 활성화** | `--enable-gpu-rasterization` 추가 | Skia 백엔드를 `None` → `GaneshGL`로 전환하여 페이지 래스터화 및 2D 캔버스 GPU 오프로드 |
| **Zero-Copy 의도적 제외** | `--enable-zero-copy` **미사용** | `vmwgfx`는 DMA-BUF `.attach`/`.map_dma_buf` 미지원 및 DKMS 브리지의 imported-surface 핸들 누적 제약(`AQ_NO_MODIFIERS=1`)이 있어, 안전하고 안정적인 표준 GL 텍스처 업로드 경로 유지 |
| **미지원 하드웨어 경로 차단** | `--disable-vulkan`, `--disable-accelerated-video-decode`, `--disable-features=Vulkan,AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,AcceleratedVideoEncoder` | `hardwareSupportsVulkan: false` (CPU `lavapipe` 폴백 방지) 및 `libva` 미지원 환경의 `vaInitialize failed` 오류 제거 |
| **Wayland & Omarchy UX 보존** | `--ozone-platform=wayland`, `--password-store=gnome-libsecret`, `TouchpadOverscrollHistoryNavigation`, `OverlayScrollbar`, 기본 확장 3종 유지 | 중복된 `--ozone-platform-hint=wayland`만 정리하고 기존 Hyprland/Omarchy 사용성 100% 유지 |

---

## 3. 적용 내역 (`~/.config/chrome-flags.conf`)

```conf
# Wayland native rendering (Hyprland / Omarchy)
--ozone-platform=wayland

# VMware Workstation Pro (SVGA3D / vmwgfx) GPU Acceleration Optimization
# 1. Bypass Chromium's VMware (0x15ad) GPU software-rendering blocklist
--ignore-gpu-blocklist
# 2. Pin ANGLE on Mesa SVGA3D OpenGL/EGL (prevents SwiftShader fallback & avoids unsupported Vulkan/lavapipe)
--use-gl=angle
--use-angle=gl
# 3. Enable hardware-accelerated GPU rasterization (Skia GaneshGL)
# Note: --enable-zero-copy is intentionally omitted to avoid vmwgfx DMA-BUF surface handle accumulation
--enable-gpu-rasterization
# 4. Disable unsupported hardware paths on VMware SVGA3D (no hardware Vulkan or VA-API)
--disable-vulkan
--disable-accelerated-video-decode
--disable-features=Vulkan,AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,AcceleratedVideoEncoder

# UX & Omarchy integration (bare-metal VA-API video flags removed)
--password-store=gnome-libsecret
--enable-features=TouchpadOverscrollHistoryNavigation,OverlayScrollbar
--load-extension=/usr/share/omarchy/default/chromium/extensions/copy-url,/usr/share/omarchy/default/chromium/extensions/yt-dlp,/usr/share/omarchy/default/chromium/extensions/whatsapp-slim
--no-default-browser-check
--no-first-run
```

---

## 4. Before / After 검증 증거 (Empirical Evidence)

| 진단 항목 (`chrome://gpu` / CDP) | 최적화 전 (Baseline) | 최적화 후 (Optimized) | 판정 |
| :--- | :--- | :--- | :--- |
| **`2d_canvas`** | `disabled_software` | **`enabled`** | GPU 가속 활성화 |
| **`gpu_compositing`** | `disabled_software` | **`enabled`** | GPU 가속 활성화 |
| **`opengl`** | `disabled_off` | **`enabled_on`** | GPU 가속 활성화 |
| **`rasterization`** | `disabled_software` | **`enabled_force`** | GPU 래스터화 활성화 |
| **`multiple_raster_threads`** | `disabled_off` | **`enabled_on`** | 멀티스레드 활성화 |
| **`webgl`** | `disabled_off` | **`enabled`** | GPU 가속 활성화 |
| **`skiaBackendType`** | `"None"` | **`"GaneshGL"`** | Skia OpenGL 활성화 |
| **`video_decode`** | `disabled_software` (`vaInitialize` 오류) | **`disabled_software`** (오류 없음) | VA-API 오류 제거 |
| **`vulkan`** | `disabled_off` | **`disabled_off`** | CPU lavapipe 방지 |
| **실제 WebGL2 프로브 (`webgl_probe.ok`)** | **`false`** | **`true`** | WebGL 2.0 정상 렌더링 |
| **WebGL Unmasked Renderer** | `null` | **`ANGLE (VMware Inc., SVGA3D; build: RELEASE; LLVM;, OpenGL ES 3.1)`** | SVGA3D 하드웨어 직결 |
| **WebGL Max Texture Size** | N/A | **`16384`** (`maxMsaaSamples: 8`) | 정상 |
| **GPU 프로세스 크래시 (`processCrashCount`)** | `0` | **`0`** (초기화 `67.8ms`, sandboxed `true`) | 안정 |

### 핵심 실측 스니펫

- **Mesa SVGA3D (`eglinfo -B`)**: `SVGA3D; build: RELEASE; LLVM;`, `OpenGL 4.3 (Core Profile) Mesa 26.3.1-arch1.3`, `OpenGL ES 3.1`
- **WebGL2 실측**: `WebGL 2.0 (OpenGL ES 3.0 Chromium)` → `ANGLE (VMware Inc., SVGA3D; build: RELEASE; LLVM;, OpenGL ES 3.1)` (`maxTextureSize: 16384`)
- **stderr 개선**: `vaapi_wrapper.cc:1793 vaInitialize failed: unknown libva error` 완전 제거 확인.

---

## 5. Chrome 업그레이드 생존 여부 검증 및 증명

- **일반 업그레이드 (`pacman -Syu`, `omarchy update`) — 100% 생존**:
  1. `pacman -Ql google-chrome`은 `/opt/google/chrome/*`, `/usr/*`만 소유하며 `$HOME`에 접근하지 않음.
  2. `/var/lib/pacman/local/google-chrome-*/install`에는 `post_upgrade()` 훅이 없고 `~/.config/chrome-flags.conf` 사용을 공식 안내함.
  3. `/usr/bin/google-chrome-stable` 래퍼가 실행 시마다 `$XDG_CONFIG_HOME/chrome-flags.conf`를 읽어 `/opt/google/chrome/google-chrome`에 전달하며, `google-chrome.desktop`도 해당 래퍼를 호출함.
- **예외 (덮어쓰기 주의)**:
  - `/usr/share/omarchy/bin/omarchy-install-browser chrome` 재실행 시 `cp -f "$OMARCHY_PATH/config/chromium-flags.conf" ~/.config/chrome-flags.conf` + `omarchy-install-video-decode`로 초기화됨.

---

## 6. GitHub 보관 및 지속 관리 방안

1. **권장 1순위 (`oomaya/omarchy-vmware-blackscreen-3d-fix`)**: VMware 전용 설정 템플릿(`configs/chrome-flags-vmware.conf`) + VMware 자동 감지 멱등 적용/복구 스크립트(`tools/setup-chrome-vmware-gpu.sh`) + 본 보고서를 함께 커밋·푸시하여 관리.
2. **권장 2순위 (`oomaya/dotfiles`)**: 베어메탈 머신의 VA-API 보호를 위해 전역 Stow 대신 `install.sh` 내 `systemd-detect-virt == vmware` 조건부 분기로만 적용.
