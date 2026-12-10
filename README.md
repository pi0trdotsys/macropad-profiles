<div align="center">

```
 ┌─────┐ ┌─────┐ ┌─────┐
 │ F13 │ │ F14 │ │ F15 │      ╭──
The HUD is clickable (keys, knob, profile dots), shrinks into a pill docked at the nearest screen edge when idle (`HudCollapse=0` turns that off; the pill is a mini pad with keys, volume ring and track), animates icon changes, muted keys pulse red, and a first-run welcome explains the controls (tray: How it works). In the `Media` profile the HUD also shows the track that is playing (title, artist, progress bar) when Windows has a media session; it is read by `scripts/media-helper.ps1`, started on demand and stopped after two idle minutes.
─╮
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

## What is it for?

A 3-key + knob pad is a tiny control surface for things you do all day: mute a call, skip a track, undo, scrub a
timeline, accept what Claude Code asks. The catch is that the pad stores **one** fixed key map, so out of the box
it can only ever do one job. **macropad-profiles turns it into seven pads in one**: the same six controls change
meaning with the app you are in, and a small on-screen HUD always tells you what each key does right now.

|  |  |  |
|:--:|:--:|:--:|
| <img src="docs/hud-spotkania.png" width="300" alt="Spotkania"><br>**On a call:** mute, camera, raise hand. Teams, Zoom and Meet each get their own shortcuts. | <img src="docs/hud-media.png" width="300" alt="Media"><br>**Listening:** previous, play/pause, next; the knob is the volume and its press mutes. The HUD shows the track and its cover. | <img src="docs/hud-claude.png" width="300" alt="Claude Code"><br>**Coding with Claude Code:** Enter, Esc, Shift+Tab; the knob scrolls or picks a slash command. |
| <img src="docs/hud-editor.png" width="300" alt="Edytor"><br>**Editing:** copy, paste, undo; the knob zooms, resizes the brush or moves along the timeline. | <img src="docs/hud-obs.png" width="300" alt="OBS"><br>**Streaming:** three scenes on the keys, the knob flips between scenes, its press mutes the mic. | <img src="docs/hud-windows.png" width="300" alt="Okna"><br>**Moving around Windows:** tabs, show desktop; the knob switches virtual desktops. |

**You switch profiles by holding the knob**, or they follow the app automatically (open Teams and the pad becomes the
meeting pad, leave it and the previous profile comes back). Hold the knob and press a key for a second layer, double-tap
a key for a third action. Everything lives in one readable text file, `profiles.ini`, so making your own profile takes minutes.

**Who it's for:** anyone with one of these cheap AliExpress macro pads (CH552, USB `1189:8890`, wired) who wants it to be
more useful than a media remote. Windows 11, free, flashed once.

## How it works

These pads store **one** key map in firmware, so they can't switch profiles on their own.
This repo flashes a neutral map once and moves all the logic to the host:

```
 pad ──► F13…F18 ──► macropad ──► profile × mode × active app ──► action
```

### Features

- **7 profiles** with sub-**modes** (the knob press cycles them)
- **Per-app overrides** inside a profile (Teams, Zoom and Meet get their own keys)
- **HUD** in the corner: pad layout with live key labels, per-profile accent colour, mode ring on the knob, press highlight, long-press progress ring, a volume arc around the knob, profile dots. It is **clickable** (keys, knob, dots work like the pad) and **draggable** (right click resets).
- **Dynamic-Island pill:** when idle the panel springs into a pill docked at the nearest screen edge (`HudCollapse=0` turns it off). The pill is a mini pad: profile, last action or track, the three keys, the knob with its volume ring. Expands fully on screen when you touch it
- **Now playing** in the Media profile: title, artist and a progress bar from the Windows media session
- Animated icon changes, muted keys pulse red, profile switches grow the name and slide the dots, first-run welcome (tray: *How it works*)
- **Layers:** hold the knob and the keys change (`K1.Shift`); release without pressing anything = next profile
- **Double-tap** (`K2.Double`) and **macros** (`seq:{Esc};;wait:120;;{Esc}`)
- **Auto-switch with memory:** leave the app and the previous profile comes back
- **Themes** (dark, light, glass, compact), optional beep, HUD follows the active monitor and stays out of full-screen apps
- **Settings window** and **export / import of a single profile** from the tray, update check on demand
- **Adaptive vector icons** on the keys (`[mic] Mute`; play/pause follows what is audible, mute and volume follow the system, a muted mic turns red), accent colour from the profile, the foreground app's icon or the wallpaper
- **Pad status in the tray** (icon turns into a grey ring when the pad is unplugged), **Flash pad…** from the menu
- **Hold-to-repeat** (`Repeat=K1,K2`), knob **sensitivity / acceleration** (`KnobDiv`, `KnobAccel`)
- **Settings window with live HUD preview**, per-app editing, **diagnostic report** for bug reports
- **[Profile gallery](docs/gallery/)** (Discord, VS Code, Browser, Presentation); a lone `macropad.exe` creates its own config in `%APPDATA%\MacroPad`
- **One text config**, `profiles.ini`: save it and it reloads, nothing to re-flash
- **One-command install**, health-check script, optional compiled `macropad.exe`

<p align="center">
  <img src="docs/hud-pill.png" width="420" alt="The idle pill, docked to the screen edge">
</p>

## Install

```powershell
git clone https://github.com/pi0trdotsys/macropad-profiles
cd macropad-profiles
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

It installs AutoHotkey v2 and UsbDk (winget), downloads the flashing tool, flashes the key map,
adds autostart and starts the program. **If UsbDk was just installed, restart Windows and run it again.**

| Option | Effect |
|---|---|
| `-Exe` | use the compiled `macropad.exe` (no AutoHotkey needed) |
| `-SkipFlash` | don't touch UsbDk, the flashing tool or the pad |
| `-NoAutostart` | no Startup shortcut |
| `-Force` | overwrite your `profiles.ini` |
| `-DryRun` | print what would happen, change nothing |
| `-InstallDir` | default `%USERPROFILE%\MacroPad` |

Check the result any time:

```powershell
powershell -File .\scripts\doctor.ps1
```

## Profiles

| Profile | Keys 1 / 2 / 3 | Knob ↺ / ↻ | Knob press |
|---|---|---|---|
| `Media` | prev · play/pause · next | volume − / + | mute |
| `Edytor` | copy · paste · undo | by mode: zoom · brush size · timeline | next mode |
| `Montaż` | `J` · `K` · `L` | by mode: frame ◂ ▸ · edit point ▴ ▾ | next mode |
| `OBS` | scene 1 · 2 · 3 | previous / next scene | mute mic |
| `Claude Code` | `Enter` · `Esc` · `Shift+Tab` | by mode: `↑ ↓` · `PgUp PgDn` · slash commands | next mode |
| `Spotkania` | mute · camera · raise hand | volume − / + | mute (Teams / Zoom: share screen) |
| `Okna` | prev tab · next tab · show desktop | virtual desktop ◂ / ▸ | Task View |

Long-press the knob (600 ms) for the next profile, or use the tray menu or `Ctrl+Alt+P`.

### Claude Code · slash commands

In mode **Komendy** the knob scrolls through `Commands` (`/clear`, `/compact`, `/cost`, …), the HUD shows the
selected one and key 1 types it and presses Enter. In the other modes key 1 is plain `Enter`.

### Spotkania · per-app keys

| App | Mute | Camera | Raise hand | Knob press |
|---|---|---|---|---|
| Teams (`ms-teams.exe`, `Teams.exe`) | `Ctrl+Shift+M` | `Ctrl+Shift+O` | `Ctrl+Shift+K` | share `Ctrl+Shift+E` |
| Zoom | `Alt+A` | `Alt+V` | `Alt+Y` | share `Alt+S` |
| anything else (Meet in a browser) | `Ctrl+D` | `Ctrl+E` | `Ctrl+Alt+H` | mute system |

### OBS hotkeys

Assign these global hotkeys in *OBS → Settings → Hotkeys*:

| Keys | Action |
|---|---|
| `Ctrl+Alt+Shift+1/2/3` | switch to scene 1 / 2 / 3 |
| `Ctrl+Alt+Shift+4` / `5` | previous / next scene |
| `Ctrl+Alt+Shift+0` | mute / unmute mic |

## Configuration

Everything lives in `profiles.ini`. The program watches the file, validates it on save, and ignores a broken file
(with a toast) instead of crashing.

```ini
[settings]
Order=Media, Edytor, Claude Code        ; profile order
LongPressMs=600
AutoSwitch=0                            ; follow the foreground app
Hud=auto                                ; auto (fades out) | pinned (stays dimmed) | off
HudAutoHideMs=2500
HudSize=85                              ; percent of the full size (also in the tray menu)
HudIdleOpacity=55                       ; percent, used by "pinned"
Theme=dark                              ; dark | light | glass | compact
Sound=0                                 ; quiet beep on profile / mode change
HudInFullscreen=0                       ; 1 = show the HUD over full-screen windows
DoubleTapMs=300
RepeatDelayMs=400                       ; for keys listed in a profile's Repeat=K1,K2
RepeatMs=80
AccentSource=profile                    ; profile | app (foreground app icon) | wallpaper
KnobAccelMax=4
PadId=1189:8890                         ; USB vendor:product for the tray connection indicator
OverlayPos=bottom-right                 ; top-left | top-right | bottom-left | bottom-right

[apps]                                  ; used when auto-switch is on
obs64.exe=OBS

[Edytor]
Accent=#a371f7                          ; HUD colour of this profile
Modes=Zoom, Pędzel
C=@cycle-mode | Mode                    ; "| Label" is the text shown on the HUD
K1=^c | Copy
L.Zoom=^{WheelDown}                     ; only in mode Zoom
R.Zoom=^{WheelUp}
K2@Photoshop.exe=^+n                    ; only in Photoshop
```

**Buttons:** `K1 K2 K3` keys · `L R` knob left / right · `C` knob press.

**Actions**

| Value | Meaning |
|---|---|
| `^c`, `{Enter}`, `+{Tab}` | AutoHotkey [`Send`](https://www.autohotkey.com/docs/v2/lib/Send.htm) syntax |
| `send:KEYS` | same, explicit |
| `text:hello` | type literal text |
| `run:C:\path\app.exe` | open a program, file or URL |
| `@cycle-mode` | next mode of the profile |
| `@next-profile` | next profile |
| `@cmd-prev` `@cmd-next` `@cmd-send` | pick / type a command from `Commands` (with `CommandMode`) |
| `-` | do nothing |

**Layers, double-tap, macros**

```ini
K1.Shift=^x | Cut                       ; while the knob is held
K2.Double=seq:{Esc};;wait:120;;{Esc}    ; quick double press of K1-K3 (a key with a .Double waits DoubleTapMs first)
```

`seq:` runs steps separated by `;;`; a step is any action above or `wait:MS`.

**Icons:** a label like `[mic] Mute` draws a built-in icon above the text. Available: `mic cam hand prev next play
playpause pause mute volup voldown share close tab copy paste rec`.

**Hold and knob feel** (in a profile, or in `[settings]` for all):

```ini
Repeat=K1,K2        ; these keys repeat while held (not combined with .Double)
KnobDiv=2           ; one action per 2 knob ticks (slower, finer)
KnobAccel=1         ; fast turns repeat the action, up to KnobAccelMax times
```

**Tests:** `tests\resolve.txt` lists the action every button must resolve to; `macropad.exe --test tests\resolve.txt`
checks them (CI runs it).

**Specificity:** `K1.Mode@app.exe` › `K1@app.exe` › `K1.Mode` › `K1`. The most specific match wins.

**Check a file or a single button** (also what CI runs):

```powershell
.\macropad.exe --selftest                       # validate profiles.ini, exit 0 / 1
.\macropad.exe --resolve "Claude Code" K1 Komendy   # prints: @cmd-send
```

The tray menu also has: Flash pad… · Diagnostic report… · Accent colour from · Settings… · Theme · Export / Import profile… · Check for updates. The update check is the only
network call and happens only when you click it.

The tray menu has: profile list · auto-switch · HUD (auto-hide / always visible / off) · button preview (shows every press) · edit · reload.

## Compatible pads

The flashing tool ([`ch57x-keyboard-tool`](https://github.com/kriomant/ch57x-keyboard-tool)) supports these USB IDs.

| USB ID | Pad | Status |
|---|---|---|
| `1189:8890` | 3 keys + rotary knob (CH552) | **tested** with this repo |
| `1189:8840` | CH57x family | flashing supported, untested here |
| `1189:8842` | CH57x family | flashing supported, untested here |

Pads with more keys or knobs need a different layout in `ch57x-config.yaml` (`rows`, `columns`, `knobs`) and
extra buttons in the daemon. `scripts/doctor.ps1` prints the ID of the pad it finds.

## Manual setup

If you'd rather not use the installer:

1. `winget install AutoHotkey.AutoHotkey`
2. `winget install daynix.UsbDk`, then **restart Windows**
3. Flash once: `Get-Content .\ch57x-config.yaml -Raw | .\ch57x-keyboard-tool.exe upload`
4. Run `macropad.ahk` (or `macropad.exe`); put a shortcut to it in `shell:startup` to launch on login

## Troubleshooting

Run `scripts\doctor.ps1` first; it checks the items below.

- **`find USB device / Entity not found`**: UsbDk is missing or not active yet. Install it and restart Windows.
- **`CH57x keyboard device not found`**: UsbDk is installed but has not picked the pad up. Replug the pad; if that
  doesn't help, restart.
- **`Several compatible devices are found`**: UsbDk lists every USB interface as a device. Retry after a clean
  restart; if it persists, pass `--address` with one of the listed addresses.
- **Flashing tool hangs and won't exit**: replug the pad or restart. The installer uses a 25 s time limit so it
  can't hang forever.
- **Pad flashed but nothing happens**: turn on *Button preview* in the tray menu. If no button names show up,
  the key map was not flashed.
- **Two copies of the program** fight over the keys and look like random profile changes. `doctor.ps1` counts them.
- **Long-press does nothing**: the firmware may report press and release at once. Use the tray menu or
  `Ctrl+Alt+P`.
- **Unexpected profile changes**: auto-switch is off by default; check it isn't enabled in the tray menu.

## Build

```powershell
.\scripts\build.ps1        # downloads Ahk2Exe + AutoHotkey v2 base, writes dist\macropad.exe
```

CI (`.github/workflows/ci.yml`) parses the scripts, builds the exe, runs `--selftest` on it, validates the pad key
map with the flashing tool, and on a `v*` tag attaches `macropad.exe`, `macropad.ahk`, `profiles.ini`,
`ch57x-config.yaml` and the scripts to the release.

> Compiled AutoHotkey programs are sometimes flagged by antivirus heuristics. Build it yourself or use the `.ahk`.

## Files

```
macropad.ahk           daemon
profiles.ini           profiles and actions (edit this)
ch57x-config.yaml      firmware key map (F13–F18)
scripts/install.ps1    one-command installer
scripts/doctor.ps1     health check
scripts/build.ps1      compile macropad.exe
.github/workflows/     CI + release assets
docs/macropad.svg      diagram
```

## License

MIT

## Gallery, winget and signing

- **Gallery:** `docs/gallery/*.ini` are ready-made profiles; download one and use tray → *Import profile…*.
  CI validates every file with `macropad.exe --check-profile`. A page for it lives in `docs/index.html`
  (enable GitHub Pages with source *main / docs* to publish it).
- **winget:** every release carries `winget-manifests.zip` (portable `macropad.exe`, generated by
  `scripts/winget-manifest.ps1`, validated with `winget validate`). `scripts\winget-submit.ps1 -Version 1.5.0` downloads\r\n  them and opens the pull request to `microsoft/winget-pkgs` from your GitHub account.
- **Signing:** CI signs `macropad.exe` when the repository secrets `SIGN_CERT_BASE64` (a base64 `.pfx`) and
  `SIGN_CERT_PASSWORD` exist; without them the exe is unsigned and SmartScreen may warn.
- **Render tests:** `scripts\render-check.ps1 -Exe dist\macropad.exe` renders seven HUD variants and compares them with\r\n  `tests/golden` (`-Update` after an intended visual change). CI runs it non-blocking and uploads the renders;\r\n  commit the runner's images as golden to make it strict.
- **Start with Windows:** tray → *Start with Windows* (or Settings → Advanced) adds or removes a shortcut in your Startup folder.
- **Installer:** `macropad-setup.exe` (release asset, built by `scripts\build.ps1`) installs for the current user without admin rights: folder choice, optional Start menu and Startup shortcuts, an *Apps & features* entry, update keeps your `profiles.ini`. Silent: `/S /dir=PATH /nostartup /nomenu /norun`; remove with `/uninstall` (`/purge` also deletes profiles).
- **One copy only:** a named mutex makes autostart plus a manual start settle on a single daemon (the newer one wins).
- **CI baselines:** run the *goldens* workflow once (Actions tab); merge the branch it pushes and the render check becomes strict on the runner.
