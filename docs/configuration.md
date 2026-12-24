# Configuration

🇬🇧 English · [🇵🇱 Polski](configuration.pl.md)

All settings are in `profiles.ini`. You can change most of them in the **Settings…** window or edit the file yourself: **Tools → Edit profiles.ini** in the menu. The program notices when you save the file and checks it. If there is a mistake, it shows a message and keeps the previous version.

The file lies next to the program. If you run `macropad.exe` on its own, it creates the file in `%APPDATA%\MacroPad`.

## General settings

```ini
[settings]
Order=Media, Editing, Claude Code       ; order of the profiles
LongPressMs=600                         ; how long to hold the knob, in milliseconds
AutoSwitch=0                            ; 1 = follow the active app
Hud=auto                                ; auto (fades out) | pinned (stays dimmed) | off
HudAutoHideMs=2500                      ; how long the panel stays after a key press
HudCollapse=1                           ; 0 = do not shrink the panel to a pill
HudSize=85                              ; size in percent, 50 to 150
HudIdleOpacity=55                       ; percent, used by "pinned"
HudInFullscreen=0                       ; 1 = show the panel over full-screen windows
OverlayPos=bottom-right                 ; top-left | top-right | bottom-left | bottom-right
AlbumArt=1                              ; 0 = no album cover
Language=auto                           ; auto (like Windows) | en | pl
Theme=dark                              ; dark | light | glass | compact
AccentSource=profile                    ; profile | app (icon of the active app) | wallpaper
Sound=0                                 ; 1 = quiet beep when the profile or mode changes
DoubleTapMs=300                         ; time to wait for the second tap
RepeatDelayMs=400                       ; keys from Repeat=...: delay before repeating
RepeatMs=80                             ; and the time between repeats
KnobAccelMax=4                          ; most repeats for one fast turn
PadId=1189:8890                         ; USB ID used for the connection indicator

[apps]                                  ; used when AutoSwitch is on
obs64.exe=OBS
```

## Profiles

A profile is a section with its own name:

```ini
[Editing]
Accent=#a371f7                          ; colour of the profile
Modes=Zoom, Brush
C=@cycle-mode | Mode                    ; the text after "|" is shown on the panel
K1=^c | Copy
L.Zoom=^{WheelDown}                     ; only in the Zoom mode
R.Zoom=^{WheelUp}
K2@Photoshop.exe=^+n                    ; only in Photoshop
```

`K1`, `K2` and `K3` are the keys, `L` and `R` turn the knob left and right, and `C` is the knob press.

When several lines fit, the most exact one wins: `K1.Mode@app.exe`, then `K1@app.exe`, then `K1.Mode`, then `K1`.

## Actions

| Value | What it does |
|---|---|
| `^c`, `{Enter}`, `+{Tab}` | presses keys, written as in AutoHotkey [`Send`](https://www.autohotkey.com/docs/v2/lib/Send.htm) |
| `send:KEYS` | the same, written explicitly |
| `text:hello` | types text |
| `run:C:\path\app.exe` | opens a program, file or web page |
| `@cycle-mode` | next mode of the profile |
| `@next-profile` | next profile |
| `@cmd-prev` `@cmd-next` `@cmd-send` | choose and type a command from the `Commands` list, in the mode set by `CommandMode` |
| `-` | does nothing |

## Layers, double taps and macros

```ini
K1.Shift=^x | Cut                       ; while you hold the knob
K2.Double=seq:{Esc};;wait:120;;{Esc}    ; two quick taps
```

- `Shift` works while you hold the knob. If you let go without pressing any key, the program goes to the next profile.
- `Double` works for the three keys. A key with this action waits `DoubleTapMs` before it does its normal job.
- `seq:` runs steps separated by `;;`. A step is any action from the table or `wait:` with a time in milliseconds. A `text:` step must not contain `;;`.

## Holding keys and the knob

Put these lines in a profile, or in `[settings]` for all profiles:

```ini
Repeat=K1,K2        ; these keys repeat while you hold them, not together with .Double
KnobDiv=2           ; one action for every 2 steps of the knob
KnobAccel=1         ; fast turns repeat the action, up to KnobAccelMax times
```

## Icons

A label such as `[mic] Mute` draws an icon above the text. You can use: `mic` `cam` `hand` `prev` `next` `play` `playpause` `pause` `mute` `volup` `voldown` `share` `close` `tab` `copy` `paste` `rec`.

## Program menu

Click the icon next to the clock with the right button:

- **Profiles**, **Auto-switch by app**, **Start with Windows** and **Settings…**
- **Look:** visibility, theme, size, accent colour, language and **Reset position**, which puts the panel back in its corner. A right click on the panel does the same.
- **Tools:** export and import of a profile, **Flash pad…**, **Diagnostic report…**, **Button preview (debug)**, **Edit profiles.ini** and **Check for updates**
- **How it works…**, **Reload** and **Exit**

The icon turns into a grey ring when the pad is unplugged.

## Checking the file

```powershell
.\macropad.exe --selftest                            # checks profiles.ini
.\macropad.exe --resolve "Claude Code" K1 Commands    # shows what a button does, here @cmd-send
.\macropad.exe --check-profile discord.ini           # checks a profile before you import it
```
