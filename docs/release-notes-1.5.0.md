## MacroPad 1.5.0: a visual overhaul

(Also includes everything from 1.4.0: the clickable HUD, the Dynamic-Island style pill, now-playing, animations and the first-run tour.)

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

### Project
- `scripts/render-check.ps1` renders seven HUD variants and compares them with `tests/golden`.
- `scripts/winget-submit.ps1` submits a released version to winget-pkgs.
- Command line modes no longer raise an error dialog when stdout is not redirected.

### Known limits
- The glass theme is a gradient look; real Acrylic blur is not used.
- The render check is non-blocking in CI until baselines from the runner are committed.
