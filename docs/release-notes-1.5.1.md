## MacroPad 1.5.1: a visual overhaul, installer and fixes

(1.5.0 was tagged before CI had run and is superseded by this release. Also includes everything from 1.4.0: the clickable HUD, the Dynamic-Island style pill, now-playing, animations and the first-run tour.)

### Look
- Segoe UI Variable typography with a consistent size scale and fixed-width digits for times and volume.
- Keys with depth: gradient, top highlight, soft shadow and a springy press.
- Subtle top light on the panel, stronger on the glass theme.
- Album cover in the Media profile, with the accent colour taken from the cover (can be turned off).

### Motion
- Ripples leave the knob when you turn it, and the volume arc glides to the new level.
- A big volume number shows in the knob for a moment after a change.
- Content arrives in three beats when the HUD expands from the pill.

### Windows
- Settings reworked in the HUD style: dark sidebar (Buttons / Look / Advanced) with the live preview always visible.
- Tidier tray menu: profiles first, then **Look** and **Tools** submenus.
- New tray item and setting **Start with Windows** (Startup shortcut).
- Step-by-step tour that highlights the control each step talks about.

### Install and reliability
- **macropad-setup.exe**: installs for the current user without admin rights (folder, Start menu and Startup shortcuts, Apps & features entry). An update keeps your profiles.ini. Silent: `/S /dir=PATH`; remove with `/uninstall`.
- Only one daemon runs: autostart plus a manual start settle on a single copy (the newer one wins).
- The pill shows a mini album cover; keys with a double-tap action carry a ×2 chip.
- Command line modes (selftest, mapping tests, render) fail fast instead of waiting in an error dialog.

### Project
- `scripts/render-check.ps1` renders seven HUD variants and compares them with `tests/golden`.
- `scripts/winget-submit.ps1` submits a released version to winget-pkgs.
- Command line modes no longer raise an error dialog when stdout is not redirected.

### Known limits
- The glass theme is a gradient look; real Acrylic blur is not used.
- The render check is non-blocking in CI until baselines from the runner are committed.
