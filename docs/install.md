# Installation options

🇬🇧 English · [🇵🇱 Polski](install.pl.md)

The quickest way is described in the [README](../README.md#getting-started). This page is for everything else.

## Options of install.ps1

| Option | What it does |
|---|---|
| `-Exe` | uses the compiled `macropad.exe`, so AutoHotkey is not needed |
| `-SkipFlash` | leaves UsbDk, the flashing tool and the pad alone |
| `-NoAutostart` | does not add the program to autostart |
| `-Force` | replaces your `profiles.ini` with the default one |
| `-DryRun` | only shows what would happen |
| `-InstallDir` | another folder. The default is `%USERPROFILE%\MacroPad` |

## macropad-setup.exe

The installer from the [latest release](https://github.com/pi0trdotsys/macropad-profiles/releases/latest) works for the current user and does not need administrator rights. It lets you choose the folder, a Start menu shortcut and autostart, and adds the program to the list of installed apps. An update keeps your `profiles.ini`.

It does not flash the pad. A new pad has to be flashed once with `install.ps1` or by hand, as described below.

Without any windows:

```powershell
.\macropad-setup.exe /S /dir=C:\Tools\MacroPad /nostartup /nomenu /norun
.\macropad-setup.exe /uninstall /S
```

`/uninstall` keeps your profiles. Add `/purge` to delete them too.

## By hand

1. `winget install AutoHotkey.AutoHotkey`
2. `winget install daynix.UsbDk`, then **restart Windows**.
3. Download [ch57x-keyboard-tool](https://github.com/kriomant/ch57x-keyboard-tool/releases) and flash the pad once:

   ```powershell
   Get-Content .\ch57x-config.yaml -Raw | .\ch57x-keyboard-tool.exe upload
   ```

4. Run `macropad.ahk` or `macropad.exe`. To start it with Windows, choose **Start with Windows** in its menu.

## Good to know

- Only one copy runs at a time. If you start a second one, the newer copy takes over.
- **Start with Windows** in the menu adds or removes a shortcut in your Startup folder.
- `macropad.exe` works without any other files. It then creates its settings in `%APPDATA%\MacroPad`.
- The `.exe` files may be unsigned. In that case Windows SmartScreen can show a warning.
