# `vmwgfx` PRIME `tfile` 레퍼런스 누수 수정 및 배포 가이드

## 1. 적용 완료된 코드 수정

### 수정 파일
- `dkms/src/vmwgfx_prime.c`
- `patches/vmwgfx-bridge-fix.patch`

### 변경 핵심 (`vmw_prime_import_bridge_close`)
1. `struct vmw_prime_import_bridge`에 `struct drm_file *owner_file` 및 `atomic_t tfile_ref_active` 필드 추가.
2. `vmw_prime_fd_to_handle()` 성공 경로에서 `owner_file = file_priv`, `atomic_set(&bridge->tfile_ref_active, 1)` 초기화 (실패 경로에서는 `drm_gem_object_put` 이후 `bridge`를 건드리지 않고 기존처럼 `ttm_ref_object_base_unref(tfile, ttm_handle)`만 실행하여 UAF 원천 차단).
3. `drm_gem_object_funcs.close = vmw_prime_import_bridge_close` 콜백 등록:
   - `DRM_IOCTL_GEM_CLOSE` 또는 프로세스 종료(`drm_gem_release`, `vmw_postclose` 이전 실행) 시 정확히 1회 호출.
   - `file_priv == bridge->owner_file` 및 `atomic_xchg(&bridge->tfile_ref_active, 0)` 가드로 `GEM_FLINK`/`GEM_OPEN`을 통한 타 클라이언트 `tfile` 오해제·이중 해제 방지.
   - `ttm_ref_object_base_unref(vmw_fp->tfile, bridge->ttm_handle)`를 호출하여 `ttm_prime_fd_to_handle()`이 생성한 `tfile` 레퍼런스를 대칭 해제.

### 빌드 검증 결과
- `7.3.6-11-omarchy` 커널 헤더 기준 `make -C /lib/modules/7.3.6-11-omarchy/build M=/tmp/vmwgfx-build-test modules` 실행 → **`vmwgfx_prime.o` 및 `vmwgfx.ko` 경고 0 / 오류 0 빌드 성공**.

---

## 2. 적용 내역 추적표 (Change Tracking)

| 우선순위 | 조치 항목 | 적용 내용 | 상태 | 검증 결과 |
| :---: | --- | --- | :---: | --- |
| 1 | `vmwgfx` PRIME `tfile` 누수 패치 | `dkms/src/vmwgfx_prime.c`, `patches/vmwgfx-bridge-fix.patch`에 `vmw_prime_import_bridge_close` (`.close`) + `owner_file`/`atomic_t` 가드 추가 | 완료 | 커밋 `2fd34d8`, 경고 0/오류 0 빌드 |
| 1 | DKMS 재빌드 및 UKI 반영 | `vmwgfx-workaround/1.0` (`7.3.6-11-omarchy`, `7.3.6-arch1-2`) 재설치 + `limine-mkinitcpio` + 재부팅 | 완료 | `vmwgfx-gem-check` `EXIT=0`, `GPUActive` 7.77 GiB → 362 MiB |
| 2 | 브라우저 프리웜 비활성화 | `systemctl --user mask --now omarchy-browser-prewarm.service` (Helium과 Brave Origin 병행 시 백그라운드 상주 제거) | 완료 | 사용자 적용 완료 (재부팅 후 유지) |
| 3 | `sysctl.d` 충돌 파일 정리 | `/etc/sysctl.d/99-performance.conf` → `.bak` 백업 제거 + `sysctl --system` | 완료 | `vm.swappiness=1`, `vm.dirty_background_bytes=67108864`, `vm.dirty_bytes=268435456`, `vm.vfs_cache_pressure=100` |

## 3. 재부팅 후 실측 검증 결과

- **메모리 상태**: `MemAvailable: 10.75 GiB` (`11,273,536 kB`), `SwapUsed: 0 B`, `GPUActive: 362 MiB` (`370,404 kB`)
- **누수 회귀 테스트** (cross-fd `1920x1080` ~8 MB × 50회 = ~400 MB `drmPrimeFDToHandle` + `drmCloseBufferHandle` 후 importing fd 유지 상태에서 측정):
  - `GPUActive before=371432 kB, after_50x8MB_while_fd_open=371432 kB (delta=+0 kB), after_fd_close=371432 kB`


