# Omarchy 4.6.0-1 VMware Fix Verification & Hyprland `anr_missed_pings` Resolution

- **Date**: 2026-12-05
- **Host / OS**: Omarchy `4.6.0-1` (upgraded from `4.5.0-3`), Hyprland `0.57.2-12` (upgraded from `0.56.2-4`)
- **Kernels**: `7.3.6-11-omarchy` (`linux-omarchy 1:7.3.6-11`, active) + `7.3.6-arch1-2` (`linux 7.3.6.arch1-2`, secondary)

---

## 1. Omarchy 4.6.0-1 VMware Fix Verification

> [!TIP]
> **Verdict: PASS (정상 적용 완료 — 긴급 Fix 불필요)**
> `omarchy 4.6.0-1` 및 커널 `7.3.6` 업그레이드 과정에서 DKMS 자동 재빌드, 양쪽 커널 UKI 재생성, `vmwgfx-boot-guard`, 하드웨어 3D 가속(`SVGA3D`)이 모두 무결하게 유지되었습니다.

### 1.1 Verification Evidence Matrix

| Check | Result | Evidence |
| :--- | :---: | :--- |
| **Pacman Hook Order** | PASS | `/var/log/pacman.log` (`15:29–15:41`): `71-dkms-remove.hook` (7.2.11 / 7.2.15 제거) → 커널/헤더 업그레이드 → `70-dkms-install.hook` (`7.3.6-11-omarchy` & `7.3.6-arch1-2` 재빌드) → `90-mkinitcpio-install.hook` (양쪽 UKI 재생성) 순으로 정상 실행. 레거시 `95-vmwgfx-patch.hook` 없음. |
| **Dual-Kernel DKMS** | PASS | `dkms status`: `vmwgfx-workaround/1.0, 7.3.6-11-omarchy, x86_64: installed` 및 `7.3.6-arch1-2, x86_64: installed`. |
| **Loaded Module Match** | PASS | `/sys/module/vmwgfx/srcversion` == `modinfo -F srcversion vmwgfx` == `DF747BDBD110AA5B4CBBA35`. 경로: `/lib/modules/7.3.6-11-omarchy/updates/dkms/vmwgfx.ko.zst`. |
| **vermagic & `modules.dep`** | PASS | 두 커널 모두 `vermagic` 일치(`7.3.6-11-omarchy`, `7.3.6-arch1-2`) 및 `modules.dep`가 `updates/dkms/vmwgfx.ko.zst`로 해석됨. |
| **Bridge Symbols** | PASS | 두 커널의 `vmwgfx.ko.zst` 모두에 `vmw_prime_import_bridge`, `vmw_prime_import_bridge_free`, `vmw_prime_import_bridge_funcs`, `vmw_prime_resolve_handle` 심볼 포함 확인. |
| **Repo Zero-Diff Sync** | PASS | `dkms/src/dkms.conf`, `systemd/vmwgfx-boot-guard.sh`, `tools/vmwtest.c` 모두 설치본과 diff 0. |
| **Live GEM Close Test** | PASS | `/usr/local/libexec/vmwgfx-gem-check` exit `0` (`drmPrimeFDToHandle -> ret=0`, `drmCloseBufferHandle -> ret=0 errno=0`, `RESULT: PATCH IS NOT REQUIRED`). |
| **3D Acceleration (`SVGA3D`)** | PASS | `eglinfo -B` (GBM): `VMware, Inc.` / `SVGA3D; build: RELEASE; LLVM;` / `OpenGL 4.3 (Core Profile) Mesa 26.3.1-arch1.3`. |
| **Boot Guard Service** | PASS | `vmwgfx-boot-guard.service` `active (exited)` (`status=0/SUCCESS`), `/run/environment.d/99-vmwgfx-safemode.conf` 및 `/run/vmwgfx-unpatched-warning` 미생성(소프트웨어 폴백 미발동). |

### 1.2 Preventive Watchlist (현재 문제 없음, 향후 모니터링 항목)

1. **`omarchy-boot-secure` (1.1.4-1) 신규 설치**:
   - 현재 VMware UEFI에서 `Secure Boot: disabled`(`bootctl status` 확인)이므로 DKMS 자체 서명 키(`DKMS module signing key`)로 서명된 `vmwgfx.ko.zst`가 정상 로드됩니다.
   - **향후 Secure Boot를 활성화할 경우** MOK/sbctl에 DKMS 서명 키를 등록해야 커널 lockdown 차단을 방지할 수 있습니다.
2. **DKMS 소스 스냅샷 vs 커널 7.4+ ABI Drift**:
   - `/usr/src/vmwgfx-workaround-1.0/`는 `7.3.6`에서도 경고/오류 없이 빌드되었으나, 향후 `7.4+` 이상에서 DRM/TTM 내부 API가 변경되면 업스트림 `drivers/gpu/drm/vmwgfx/` 기준으로 리베이스가 필요할 수 있습니다.

---

## 2. Hyprland Config Error (`misc.anr_missed_pings`) 해결

### 2.1 Screenshot Error

```text
Your config has errors:
/home/rand/.config/hypr/hyprland.lua:28: error setting 'misc.anr_missed_pings': value 0 is less than the minimum of 1
```

### 2.2 Root Cause (원인)

1. `omarchy 4.6.0-1` 업그레이드와 함께 `hyprland`가 `0.56.2-4` → `0.57.2-12`로 업그레이드되었습니다.
2. Hyprland `0.57.2`부터 `misc:anr_missed_pings` 옵션의 스키마 범위(`min: 1`, `max: 20`)를 엄격하게 검증합니다(`hyprctl descriptions -j` 확인).
3. [hyprland.lua](file:///home/rand/dotfiles/hyprland/.config/hypr/hyprland.lua#L28-L41) (GNU Stow 심볼릭 링크: `~/.config/hypr/hyprland.lua → ../../dotfiles/hyprland/.config/hypr/hyprland.lua`)의 VM 분기 블록 안에 `enable_anr_dialog = false`와 함께 `anr_missed_pings = 0`이 중복 설정되어 있어 스키마 검증 오류가 발생했습니다.

### 2.3 Fix Applied (적용 내용)

- Stow 원본 파일 [hyprland.lua](file:///home/rand/dotfiles/hyprland/.config/hypr/hyprland.lua#L32-L40)에서 `anr_missed_pings = 0`을 제거하고, `enable_anr_dialog = false`만 유지하도록 수정했습니다(Hyprland ≥ 0.57 `min=1` 제약 주석 추가).

### 2.4 Recurrence Prevention (재발 방지)

1. **Single Source of Truth 수정**: GNU Stow 원본(`~/dotfiles/hyprland/.config/hypr/hyprland.lua`)을 직접 수정하여 재-stow나 다른 머신 동기화 시 회귀를 차단했습니다.
2. **인라인 가드 주석**: `hyprland.lua`에 `anr_missed_pings = 0` 금지 사유를 명시했습니다.
3. **전체 Hyprland Lua 구문 감사**: `~/.config/hypr/*.lua` 전체 구문 검사(`luac -p`) 완료.
4. **권장 후속 조치**: `~/dotfiles`에서 수정된 `hyprland/.config/hypr/hyprland.lua`를 커밋/푸시하여 멀티 머신 환경에 반영하세요.

### 2.5 Verification Evidence (해결 증거)

- `hyprctl reload` → `ok`
- `hyprctl configerrors` → empty (0 errors)
- `luac -p ~/.config/hypr/*.lua` → `luac syntax: OK`
- `hyprctl getoption misc:enable_anr_dialog` → `bool: false (set: true)`
- `hyprctl getoption misc:anr_missed_pings` → `int: 3 (set: true)`
- `hyprctl getoption cursor:no_hardware_cursors` → `int: 1 (set: true)`
