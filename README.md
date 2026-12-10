<div align="center">

```
 ┌─────┐ ┌─────┐ ┌─────┐
 │ F13 │ │ F14 │ │ F15 │      ╭───╮
 └─────┘ └─────┘ └─────┘      │ ◉ │  F16 ↺   F17 ↻   F18 ●
                              ╰───╯
```

# macropad-profiles

**Multi-profile control for the cheap 3-key + rotary-knob macro pad (CH552 / `1189:8890`).**
The pad speaks plain F13–F18. A tiny AutoHotkey v2 daemon turns them into context-aware actions.

![AutoHotkey v2](https://img.shields.io/badge/AutoHotkey-v2-334455?style=flat-square)
![Platform](https://img.shields.io/badge/platform-Windows%2011-0078D4?style=flat-square)
![Device](https://img.shields.io/badge/device-CH552%201189%3A8890-8A2BE2?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-2ea44f?style=flat-square)

</div>

<p align="center">
  <img src="docs/macropad.svg" alt="Architecture: pad sends F13-F18 over USB to macropad.ahk, which applies the active profile" width="900">
</p>

---

## Why

These pads store **one** key map in firmware, so they can't switch profiles on their own.
This repo flashes a neutral map once and moves all the logic to the host:

```
 pad ──► F13…F18 ──► macropad.ahk ──► profile + active app ──► action
```

- **6 profiles**, switched by long-press on the knob, tray menu, `Ctrl+Alt+P`, or automatically by active app
- **On-screen toast** with the current profile and mode
- **Plain text config**: edit one `.ahk` file, reload, done. Nothing to re-flash

## Profiles

| Profile | Keys 1 / 2 / 3 | Knob ↺ / ↻ | Knob press |
|---|---|---|---|
| `Media` | prev · play/pause · next | volume − / + | mute |
| `Edytor` | copy · paste · undo | per mode | cycle mode: zoom · brush size · timeline |
| `Montaż` | `J` · `K` · `L` | frame ◂ / ▸ | toggle frame ↔ edit-point jumps |
| `OBS` | scene 1 · 2 · 3 | prev / next scene | mute mic |
| `Claude Code` | `Enter` · `Esc` · `Shift+Tab` | `↑` / `↓` | `Ctrl+O` |
| `Okna` | prev tab · next tab · show desktop | virtual desktop ◂ / ▸ | Task View |

> Profile names are kept in Polish as in the source. Rename them freely in `macropad.ahk`.

### Auto-switching

Off by default, so the profile only changes when you change it. Turn it on from the tray menu; the choice and the last profile are remembered in `macropad.ini`.
`AppRules` maps a process name to a profile, e.g. `Resolve.exe → Montaż`, `obs64.exe → OBS`.
A manual switch holds until the active app changes again.

### OBS hotkeys

Assign these global hotkeys in *OBS → Settings → Hotkeys*:

| Keys | Action |
|---|---|
| `Ctrl+Alt+Shift+1/2/3` | switch to scene 1 / 2 / 3 |
| `Ctrl+Alt+Shift+4` / `5` | previous / next scene |
| `Ctrl+Alt+Shift+0` | mute / unmute mic |

## Setup

1. **Install AutoHotkey v2**
   ```powershell
   winget install AutoHotkey.AutoHotkey
   ```
2. **Install UsbDk** (the flashing tool talks to the pad through it, *not* WinUSB)
   ```powershell
   winget install daynix.UsbDk
   ```
   Restart Windows afterwards.
3. **Flash the key map** once with [`ch57x-keyboard-tool`](https://github.com/kriomant/ch57x-keyboard-tool)
   ```powershell
   Get-Content .\ch57x-config.yaml -Raw | .\ch57x-keyboard-tool.exe upload
   ```
4. **Run the daemon**
   ```powershell
   & "$env:LOCALAPPDATA\Programs\AutoHotkey\v2\AutoHotkey64.exe" .\macropad.ahk
   ```
   Put a shortcut to it in `shell:startup` to launch on login.

## Config

`macropad.ahk` top section:

| Setting | Default | Meaning |
|---|---|---|
| `LongPressMs` | `600` | knob press length that switches profile |
| `AutoSwitch` | `false` | switch profile by active app (toggle in the tray menu, remembered) |
| `Debug` | `false` | toast every pressed button (also in the tray menu) |
| `AppRules` | see file | `[process.exe, profile]` pairs |

Adding a profile is one `Actions["Name"] := Map(...)` block plus its name in `ProfileOrder`.

## Troubleshooting

- **`find USB device / Entity not found`**: UsbDk is missing or not active yet. Install it and restart.
- **`Several compatible devices are found`**: UsbDk lists each USB interface as a device. If the tool still picks none, retry after a clean restart. Don't force WinUSB on the pad's interfaces (via Zadig); it makes the flash hang.
- **Hung `ch57x-keyboard-tool.exe`** that won't die: replug the pad, or restart.
- **Long-press does nothing**: the firmware may report press and release at once. Use the tray menu or `Ctrl+Alt+P` instead.

## Files

```
macropad.ahk        profiles + daemon
ch57x-config.yaml   firmware key map (F13–F18)
```

## License

MIT
