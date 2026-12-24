<div align="center">

# macropad-profiles

**Turns the cheap 3-key macro pad with a knob into seven pads in one, each for a different job.**

🇬🇧 English · [🇵🇱 Polski](README.pl.md)

[![CI](https://github.com/pi0trdotsys/macropad-profiles/actions/workflows/ci.yml/badge.svg)](https://github.com/pi0trdotsys/macropad-profiles/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/pi0trdotsys/macropad-profiles)](https://github.com/pi0trdotsys/macropad-profiles/releases/latest)
![Windows 11](https://img.shields.io/badge/Windows-11-0078D4)
![AutoHotkey v2](https://img.shields.io/badge/AutoHotkey-v2-334455?logo=autohotkey&logoColor=white)
[![License](https://img.shields.io/github/license/pi0trdotsys/macropad-profiles)](LICENSE)

[**Download**](https://github.com/pi0trdotsys/macropad-profiles/releases/latest) · [Configuration](docs/configuration.md) · [Profile gallery](docs/gallery/) · [Report a problem](https://github.com/pi0trdotsys/macropad-profiles/issues)

</div>

This pad remembers only one set of keys, so out of the box it can do only one job. Here you flash it once with neutral keys, and a small Windows program decides what they do. The same three keys and knob mute a call, skip a track, undo a change or switch scenes in OBS, depending on the profile. A small panel on the screen always shows what each key does right now.

It is made for the wired pads with a CH552 chip sold on AliExpress (USB ID `1189:8890`).

## Screenshots

| Meetings | Music | Claude Code |
|:---:|:---:|:---:|
| <img src="docs/en/hud-meetings.png" alt="Meetings profile: mute, camera and raise hand on the keys, volume on the knob" width="270"> | <img src="docs/en/hud-media.png" alt="Media profile: previous, play or pause and next on the keys, volume on the knob" width="270"> | <img src="docs/en/hud-claude.png" alt="Claude Code profile: Enter, Esc and Shift+Tab on the keys, up and down on the knob" width="270"> |
| **Editing** | **OBS** | **Windows** |
| <img src="docs/en/hud-editing.png" alt="Editing profile: copy, paste and undo on the keys, zoom on the knob" width="270"> | <img src="docs/en/hud-obs.png" alt="OBS profile: three scenes on the keys, previous and next scene on the knob, microphone under its press" width="270"> | <img src="docs/en/hud-windows.png" alt="Windows profile: previous tab, next tab and desktop on the keys, virtual desktops on the knob" width="270"> |

<p align="center">
  <img src="docs/hud-pill.png" alt="The panel shrunk to a pill with the current track, three keys and the knob" width="400"><br>
  <sub>The panel can stay on the screen all the time. It then shrinks to this pill while you do not use the pad</sub>
</p>

## Features

- **Seven ready profiles:** media, editing, video cutting, OBS, Claude Code, meetings and Windows.
- **Can follow your apps.** Open Teams and the pad gets meeting keys. Leave it and the previous profile comes back.
- **More than three actions on three keys.** Hold the knob for a second layer or tap a key twice for another action.
- **Panel on the screen** with key names, icons, volume and the current track. You can click it like the pad and drag it anywhere.
- **Icons that tell the truth.** Play, mute and volume follow the system, and a muted microphone turns red.
- **A knob with modes.** One press switches it between zoom, brush size and timeline, for example. You can also set how fast it reacts.
- **Macros.** One key can run several steps with pauses between them.
- **Everything in one text file.** Save `profiles.ini` and the changes work at once. If the file has a mistake, the program keeps the last good version.
- **Settings window with a live preview**, four themes, and export and import of single profiles.
- **Health check.** One script checks the pad, the driver, the program and your settings.

## Getting started

### What you need

Windows 11 with `winget`, Git, and the pad on a USB cable that carries data.

### Install

```powershell
git clone https://github.com/pi0trdotsys/macropad-profiles
cd macropad-profiles
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

The script installs AutoHotkey v2 and UsbDk, downloads the flashing tool, writes the keys to the pad, adds the program to autostart and starts it. **If UsbDk was just installed, restart Windows and run the script again.** Only then is the pad flashed.

Is your pad already flashed? Then `macropad-setup.exe` from the [latest release](https://github.com/pi0trdotsys/macropad-profiles/releases/latest) is enough. It needs neither AutoHotkey nor administrator rights. Installer options, silent and manual setup are described in [docs/install.md](docs/install.md).

### First steps

1. Find the program's icon next to the clock. **How it works…** in its menu shows a short tour.
2. Hold the knob for a moment and let go to switch to the next profile. `Ctrl`+`Alt`+`P` does the same.
3. Turn on **Auto-switch by app** in the menu if profiles should follow your apps.
4. If something is wrong, run `powershell -File .\scripts\doctor.ps1`.

### Update

```powershell
git pull
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1 -SkipFlash
```

If you used `macropad-setup.exe`, download the new one and run it. Both ways keep your `profiles.ini`.

## How it works

```
 ┌─────┐ ┌─────┐ ┌─────┐      ╭───╮
 │ F13 │ │ F14 │ │ F15 │      │ ◉ │  F16 ↺   F17 ↻   F18 ●
 └─────┘ └─────┘ └─────┘      ╰───╯
```

The pad sends keys F13 to F18, which ordinary keyboards do not have. The program catches them and picks the action from the profile, its mode and the active app. That is why you never have to flash the pad again.

<p align="center">
  <img src="docs/en/macropad.svg" alt="Diagram: the pad sends F13 to F18 over USB to macropad.ahk, which applies the active profile" width="900">
</p>

## Profiles

The program speaks English and Polish: like Windows, or as you pick in **Look → Language · Język**. On a Polish Windows the ready profiles get Polish names. To rename a profile, change its section, `Order` and `[apps]` in `profiles.ini`.

| Profile | Keys 1 / 2 / 3 | Knob ↺ / ↻ | Knob press |
|---|---|---|---|
| `Media` | previous · play or pause · next | volume | mute |
| `Editing` | copy · paste · undo | zoom, brush size or timeline | next mode |
| `Video` (cutting) | `J` · `K` · `L` | frame or edit point | next mode |
| `OBS` | scene 1 · 2 · 3 | previous or next scene | mute microphone |
| `Claude Code` | `Enter` · `Esc` · `Shift`+`Tab` | `↑` `↓`, scrolling or slash commands | next mode |
| `Meetings` | mute · camera · raise hand | volume | mute, in Teams and Zoom share screen |
| `Windows` | previous tab · next tab · desktop | virtual desktops | Task View |

In the `Commands` mode of `Claude Code` the knob picks a command such as `/clear` or `/compact`, and key 1 types it and presses Enter.

More profiles are waiting in the [gallery](docs/gallery/): Discord, VS Code, browser and presentations. Download one and choose **Tools → Import profile…** in the menu.

<details>
<summary><b>Hotkeys to set in OBS</b></summary>

Assign them in OBS under **Settings → Hotkeys**:

| Keys | Action |
|---|---|
| `Ctrl`+`Alt`+`Shift`+`1` / `2` / `3` | scene 1 / 2 / 3 |
| `Ctrl`+`Alt`+`Shift`+`4` / `5` | previous / next scene |
| `Ctrl`+`Alt`+`Shift`+`0` | mute or unmute the microphone |

</details>

<details>
<summary><b>Meeting keys in each app</b></summary>

| App | Mute | Camera | Raise hand | Knob press |
|---|---|---|---|---|
| Teams | `Ctrl`+`Shift`+`M` | `Ctrl`+`Shift`+`O` | `Ctrl`+`Shift`+`K` | share screen, `Ctrl`+`Shift`+`E` |
| Zoom | `Alt`+`A` | `Alt`+`V` | `Alt`+`Y` | share screen, `Alt`+`S` |
| others, such as Meet in a browser | `Ctrl`+`D` | `Ctrl`+`E` | `Ctrl`+`Alt`+`H` | mute the system |

</details>

## Configuration

Use **Settings…** in the menu or edit `profiles.ini`:

```ini
[Editing]
Accent=#a371f7                  ; colour of this profile
K1=^c | Copy                    ; Ctrl+C, and the name shown on the panel
K1.Shift=^x | Cut               ; while you hold the knob
K2@Photoshop.exe=^+n            ; only in Photoshop
```

All settings, actions, icons and macros are described in [docs/configuration.md](docs/configuration.md).

## Compatible pads

| USB ID | Pad | Status |
|---|---|---|
| `1189:8890` | 3 keys and a knob (CH552) | **tested** |
| `1189:8840` | CH57x family | the flashing tool supports it, not tested here |
| `1189:8842` | CH57x family | the flashing tool supports it, not tested here |

`doctor.ps1` shows the ID of your pad. A pad with more keys needs a different layout in `ch57x-config.yaml` and extra buttons in the program.

## Troubleshooting

Start with `scripts\doctor.ps1`, which checks most of these things.

- **`find USB device / Entity not found`:** UsbDk is missing or not active yet. Install it and restart Windows.
- **`CH57x keyboard device not found`:** unplug the pad and plug it in again. If that does not help, restart Windows.
- **`Several compatible devices are found`:** restart Windows and try again. If it comes back, add `--address` with one of the listed addresses.
- **The flashing tool hangs:** plug the pad in again or restart. The installer gives up by itself after 25 seconds.
- **The pad is flashed but nothing happens:** turn on **Tools → Button preview (debug)**. If no names show up when you press keys, the pad was not flashed.
- **Profiles change by themselves:** check that **Auto-switch by app** is off and that only one copy of the program is running.
- **Holding the knob does nothing:** some pads report press and release at the same moment. Use the menu or `Ctrl`+`Alt`+`P`.
- **Antivirus warns about the `.exe`:** this happens with compiled AutoHotkey programs. Use `macropad.ahk` or build the `.exe` yourself.

## Privacy

The program works offline. It connects to the internet only when you click **Check for updates**, and then it only asks GitHub for the latest version. The installation script downloads AutoHotkey, UsbDk and the flashing tool.

The track title and cover come from Windows and stay on your computer. The diagnostic report lists the apps you used the pad in. It is never sent by itself, so read it before you paste it anywhere.

## Tech stack

- AutoHotkey v2 for the program, the panel and the installer
- PowerShell for the setup, health check, build and media helper scripts
- [ch57x-keyboard-tool](https://github.com/kriomant/ch57x-keyboard-tool) and UsbDk for flashing

## Development

```powershell
.\scripts\build.ps1                              # writes dist\macropad.exe and dist\macropad-setup.exe
.\dist\macropad.exe --selftest                   # checks profiles.ini
.\dist\macropad.exe --test tests\resolve.txt     # checks what each button does
```

[CI](.github/workflows/ci.yml) runs these checks for every change. The file list, image tests, signing and winget are described in [docs/development.md](docs/development.md).

## Project status

Active and used with one pad, `1189:8890`. The track title and cover need `media-helper.ps1`, which is built into the `.exe`. The script version from `install.ps1` does not copy it yet.

## License

[MIT](LICENSE)
