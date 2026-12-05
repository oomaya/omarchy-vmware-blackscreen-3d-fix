# Project Artifacts Index

A catalog of all technical investigations, architecture plans, benchmarks, and walkthroughs for the VMware Black Screen 3D Fix project.

| Artifact | Type | Description |
| :--- | :---: | :--- |
| [pre-reboot-automation-implementation-plan.md](pre-reboot-automation-implementation-plan.md) | Plan | Architectural plan for ALPM pacman pre-reboot automation hook and handler |
| [pre-reboot-automation-walkthrough.md](pre-reboot-automation-walkthrough.md) | Walkthrough | Verification and usage instructions for `tools/install-automation.sh` |
| [hardware-3d-verification-plan.md](hardware-3d-verification-plan.md) | Plan | Plan to verify VMware host GPU 3D acceleration and disable software rasterizer |
| [hardware-3d-walkthrough.md](hardware-3d-walkthrough.md) | Walkthrough | Step-by-step resolution of Hyprland 3D acceleration overrides |
| [hardware-3d-benchmarks.md](hardware-3d-benchmarks.md) | Report | Benchmark comparison (SVGA3D vs llvmpipe: 1,025 score, up to 72× speedup) |
| [eglinfo_freeze_root_cause.md](eglinfo_freeze_root_cause.md) | Diagnosis | Root-cause analysis of the Xwayland wrapper loop causing silent EGL freezes |
| [telegram-native-migration-walkthrough.md](telegram-native-migration-walkthrough.md) | Walkthrough | Migration to official Arch native `telegram-desktop` and dotfiles purge |
| [kernel-update-blackscreen-gap-analysis-and-plan.md](kernel-update-blackscreen-gap-analysis-and-plan.md) | Plan | Gap analysis of the 2026-10-18 pacman hook lock collision & future prevention architecture |
| [dkms-and-boot-guard-implementation-walkthrough.md](dkms-and-boot-guard-implementation-walkthrough.md) | Walkthrough | Deployment guide for `vmwgfx-workaround-dkms` and `vmwgfx-boot-guard` service |
| [vmwgfx-cursor-lag-plan.md](vmwgfx-cursor-lag-plan.md) | Plan | Phased Win11 VMware + Hyprland software cursor & sensitivity remediation plan |
| [vmwgfx-cursor-regression-test-plan.md](vmwgfx-cursor-regression-test-plan.md) | Plan | Regression vectors, TC-1..TC-5 test cases, and 1-line verification command |
| [vmwgfx-cursor-lag-walkthrough.md](vmwgfx-cursor-lag-walkthrough.md) | Walkthrough | Applied `hyprland.lua` post-HyprMod guard, `/etc/environment` cleanup, and verification |
| [vmwgfx-kernel-7.2.15-4-dkms-guard-walkthrough.md](vmwgfx-kernel-7.2.15-4-dkms-guard-walkthrough.md) | Walkthrough | Post-update audit (`7.2.15-4-omarchy`), `card1` boot-guard fix, legacy hook removal, CI green, and dual-kernel (`linux` + `linux-omarchy`) DKMS verification |
| [omarchy-4.6.0-1-vmware-verification-and-hyprland-anr-fix.md](omarchy-4.6.0-1-vmware-verification-and-hyprland-anr-fix.md) | Audit | Omarchy 4.6.0-1 (`7.3.6-11-omarchy`) DKMS verification and Hyprland 0.57 `anr_missed_pings` fix |
| [firefox-vmware-hwaccel-mouse-lag-walkthrough.md](firefox-vmware-hwaccel-mouse-lag-walkthrough.md) | Walkthrough | Firefox 161 + Mesa 26.3 `EGL_EXT_platform_device` shim for `SVGA3D` Hardware WebRender, `hyprmod` cleanup, and VMware `VMMouse` cursor fix |
