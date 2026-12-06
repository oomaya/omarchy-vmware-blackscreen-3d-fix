# VMware Workstation + Wayland 조건부 Chrome GPU 최적화 (`dotfiles` & `fleet-sync`) 구현 계획

- **작성일**: 2026-12-06
- **대상 레포지토리**: `oomaya/dotfiles`, `oomaya/omarchy-vmware-blackscreen-3d-fix`
- **Quota Gate**: Gemini Weekly `98.09%` 잔여 / 5h `94.37%` 잔여, Claude `100%` 잔여 → **GO** (예상 ~18k tokens)

## 핵심 설계 요약
1. **단일 통합 지점**: `fleet-sync`는 `~/dotfiles/install.sh --sync`를 호출하므로 `stage_reload()` 내 **`Stage 3.8: sync_vmware_wayland_workarounds()`** 추가만으로 `./install.sh`, `fleet-sync`, `./install.sh --fleet`(Tailscale SSH 롤아웃) 4가지 경로를 모두 커버.
2. **SSH-safe VMware + Wayland 감지기**: 원격 SSH `fleet-sync`에서는 `$WAYLAND_DISPLAY`/`$XDG_SESSION_TYPE`이 비어 있으므로, `systemd-detect-virt == vmware` / PCI `15ad:0405` + (`WAYLAND_DISPLAY` / `$XDG_RUNTIME_DIR/wayland-*` 소켓 / `Hyprland|niri|sway|kwin_wayland|gnome-shell` 프로세스 / `omarchy` 프로파일) 복합 감지로 False Negative 방지.
3. **Phase 1 (`omarchy-vmware-blackscreen-3d-fix`)**: `tools/setup-chrome-vmware-gpu.sh`에 SSH-safe Wayland 가드 및 Chrome 미설치 시 안전한 스킵(`exit 0`) 추가 + CI 확장.
4. **Phase 2 (`dotfiles`)**:
   - `install.sh` Stage 3.8: VMware+Wayland 노드에서만 `~/Omarchy-Black-Screen-VMware-Fix` 자동 클론/리베이스 풀 후 `google-chrome-stable` 존재 시 `tools/setup-chrome-vmware-gpu.sh` 멱등 실행. (베어메탈/X11/minimal 노드 즉시 스킵)
   - `verify.sh`: VMware+Wayland + Chrome 설치 노드에서만 `--check` 헬스체크 수행 (`--fleet` 카나리 게이트 무해).
5. **Phase 3 (검증 & 배포)**: SSH 환경변수 제거 시뮬레이션(`env -u WAYLAND_DISPLAY -u XDG_SESSION_TYPE`), 드리프트 복구 테스트, 라이브 `fleet-sync`, 양 레포 푸시 + CI Green + Handoff.
