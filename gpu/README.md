# GPU (NVIDIA)

NVIDIA settings can't be exported by a script, so this part is manual.
It uses **NVIDIA Profile Inspector**: https://github.com/Orbmu2k/nvidiaProfileInspector/releases
(a single .exe, no install).

## Back up (after you change NVIDIA settings)
1. Open `nvidiaProfileInspector.exe`.
2. Click the small arrow next to the export button (top toolbar) → **Export all customized profiles**.
3. Save it here as `gpu\nvidia-profiles.nip`.

This covers everything you changed in the NVIDIA Control Panel / NVIDIA App
(global settings and per-game profiles: low latency mode, power management, V-Sync, etc.).

## Restore on a new PC
1. Install the NVIDIA driver first.
2. Open `nvidiaProfileInspector.exe` → **Import profile(s)** (toolbar) → pick `nvidia-profiles.nip`.

Not included: display settings like resolution, refresh rate, G-Sync and colour, because they depend on the monitor. Set those again in the NVIDIA Control Panel.
