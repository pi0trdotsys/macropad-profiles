#Requires AutoHotkey v2.0
; Not "Force": --selftest / --resolve / --render must not kill a running daemon.
; The daemon replaces older copies of itself explicitly (ReplaceOtherInstances).
#SingleInstance Off
Persistent

; ============================================================
;  macropad-profiles
;@Ahk2Exe-SetName MacroPad
;@Ahk2Exe-SetDescription MacroPad profiles
;  Pad (see ch57x-config.yaml) sends plain F13-F18:
;    F13 K1   F14 K2   F15 K3   F16 knob left   F17 knob right   F18 knob press
;  This daemon maps them to actions defined in profiles.ini and shows a HUD.
;
;  Command line (used by CI and for debugging):
;    --selftest                          validate profiles.ini, exit 0/1
;    --resolve Profile Btn [Mode] [Exe]  print the action a button resolves to
;    --render Profile Mode Out.png [Btn] [Theme]   render the HUD to a PNG (Mode / Btn "-" = none)
; ============================================================

; Next to the program when profiles.ini is there (install.ps1, zip); otherwise in %APPDATA%\MacroPad
; (a lone macropad.exe, e.g. from winget, creates its own copy of the default profiles).
DataDir    := FileExist(A_ScriptDir "\profiles.ini") ? A_ScriptDir : A_AppData "\MacroPad"
ConfigPath := DataDir "\profiles.ini"
StatePath  := DataDir "\state.txt"
Lang       := PickLanguage("auto")      ; pl | en, set again from Language= once profiles.ini is read
ThemeIds   := ["dark", "light", "glass", "compact"]
AccentIds  := ["profile", "app", "wallpaper"]
Buttons    := ["K1", "K2", "K3", "L", "R", "C"]
Builtins   := ["cycle-mode", "next-profile", "cmd-next", "cmd-prev", "cmd-send"]
PhysKeys   := Map("F13", "K1", "F14", "K2", "F15", "K3",
                  "F16", "L",  "F17", "R",  "F18", "C")
Palette    := ["58a6ff", "3fb950", "f0883e", "f85149", "a371f7", "39c5cf", "d29922"]

Cfg          := Map()
ProfileOrder := []
Profile      := ""
AutoSwitch   := false
Debug        := false
LongPressMs  := 600
ModeIdx      := Map()
CmdIdx       := Map()
KeyUpCount   := Map()
LastExe      := ""
ToastGui     := ""
ConfigStamp  := ""

Version       := "1.5.3"
Theme         := "dark"        ; dark | light | glass | compact
SoundOn       := false
HudFullscreen := false         ; show the HUD over full-screen windows too
Shifted       := false         ; knob held: the "Shift" layer is active
ShiftUsed     := false
AutoReturn    := ""            ; profile to go back to when an auto-switched app loses focus
PendingTap    := Map()
DoubleMs      := 300
LastLabel     := ""
LastTick      := 0
ReservedModes := ["Shift", "Double"]
IgnoreExes    := ["explorer.exe", "ShellExperienceHost.exe", "SearchHost.exe", "StartMenuExperienceHost.exe",
                  "LockApp.exe", "AutoHotkey64.exe", "AutoHotkey32.exe", "macropad.exe"]
ThemeMenu     := ""
SizeMenu      := ""
AccentMenu    := ""
AccentSource  := "profile"     ; profile | app | wallpaper
AccentCache   := Map()
PadVidPid     := "VID_1189&PID_8890"
PadPresent    := -1            ; -1 unknown, 0 not found, 1 connected
PadWmi        := ""
TrayHicon     := 0
ActionLog     := []
Holding       := Map()
RepeatDelay   := 400
RepeatMs      := 80
KnobLast      := Map()
KnobRapid     := Map()
KnobAcc       := Map()
HudSize       := 85            ; percent of the full size
LastSound     := 0             ; tick of the last audible output (for the play / pause icon)
AudioMeter    := 0
AudioMeterT   := 0
Collapsed     := false         ; idle pinned HUD shown as a small pill
Morph         := 0.0           ; 0 full panel .. 1 pill, driven by a spring in HudTick
MorphV        := 0.0
ProfFrom      := ""
WelcomeMark   := DataDir "\welcome.done"
HudHits       := []
HudCollapse   := true          ; pinned HUD shrinks to a pill when idle
TextScale     := 1.0           ; 1.0 normal, 1.2 large text
IconPrev      := Map()
IconFrom      := Map()
IconT         := Map()
ProfPrev      := ""
ProfAnimT     := 0
PulseNeed     := false
ForceFull     := false         ; settings preview: never collapse, never show now-playing
MediaPid      := 0
MediaFile     := A_Temp "\macropad-media.txt"
Media         := Map()
MediaRaw      := ""
MediaTick     := 0
MediaChk      := 0
MediaUsedT    := 0
MediaTouch    := 0
ArtBmp        := 0
ArtVer        := 0
ArtColor      := -1
PosDisp       := -1.0
VolDisp       := -1.0
WG            := ""
VolShowT      := 0
ExpandT       := 0
AlbumArt      := true
LastShow      := 0
HudX          := ""            ; dragged position (empty = the corner from OverlayPos)
HudY          := ""
HudDragging   := false
PlayAssume    := false        ; icon state right after our own play/pause press (until the audio confirms)
PlayAssumeT   := 0
PreviewExe    := ""
PreviewN      := 0
PreviewFile   := ""
SGapp := "", SGpic := ""
RG := ""
Icons := Map()
Icons.CaseSense := "Off"
SG := "", SGp := "", SGl := "", SGacc := "", SGlv := "", SGact := "", SGlbl := ""

; HUD state
HudMode       := "auto"       ; auto | pinned | off
HudAutoHideMs := 2500
HudIdle       := 140          ; alpha (0-255) when "pinned" and idle
HudScale      := 1.0
HudGui        := ""
HudHwnd       := 0
HudHdc        := 0
HudBmp        := 0
HudOldBmp     := 0
HudG          := 0
HudBits       := 0
HudImg        := 0             ; GDI+ bitmap over the window's pixels
BgCache       := Map()         ; ready-made backdrops (shadow, panel, colour wash): drawing them each frame stutters
HudSW         := 0
HudSH         := 0
HudAlpha      := 0.0
HudTarget     := 0.0
HudBackdrop   := 0
HudFakeVol    := -1
HudLastVol    := ""
FlashT        := Map()
KnobAng       := 0.0
KnobTarget    := 0.0
LongProg      := 0.0
GdipToken     := 0
FontCache     := Map()
GlyphCache    := Map()
FmtCache      := Map()
FontRegular   := ""
FontSemi      := ""
HudMenu       := ""

; ---------------- INI PARSER (UTF-8 safe) ----------------
ParseIni(text) {
    data := Map()
    data.CaseSense := "Off"
    sect := ""
    Loop Parse, text, "`n", "`r" {
        line := Trim(A_LoopField)
        if (line = "" || SubStr(line, 1, 1) = ";" || SubStr(line, 1, 1) = "#")
            continue
        if (SubStr(line, 1, 1) = "[" && SubStr(line, -1) = "]") {
            sect := Trim(SubStr(line, 2, StrLen(line) - 2))
            if !data.Has(sect) {
                m := Map()
                m.CaseSense := "Off"
                data[sect] := m
            }
            continue
        }
        p := InStr(line, "=")
        if (!p || sect = "")
            continue
        data[sect][Trim(SubStr(line, 1, p - 1))] := Trim(SubStr(line, p + 1))
    }
    return data
}

LoadConfig() {
    if !FileExist(ConfigPath)
        return Map()
    return ParseIni(FileRead(ConfigPath, "UTF-8"))
}

HasValue(arr, v) {
    for x in arr
        if (x = v)
            return true
    return false
}

ListOf(sec, key) {
    out := []
    if !sec.Has(key)
        return out
    for item in StrSplit(sec[key], ",", " `t")
        if (item != "")
            out.Push(item)
    return out
}

; "K1.Zoom@Zoom.exe" -> ["K1", "Zoom", "Zoom.exe"]
SplitKey(key) {
    at   := InStr(key, "@")
    exe  := at ? SubStr(key, at + 1) : ""
    head := at ? SubStr(key, 1, at - 1) : key
    dot  := InStr(head, ".")
    btn  := dot ? SubStr(head, 1, dot - 1) : head
    mode := dot ? SubStr(head, dot + 1) : ""
    return [btn, mode, exe]
}

; "^c | Copy" -> ["^c", "Copy"]
SplitLabel(raw) {
    p := InStr(raw, " | ", , -1)
    if p
        return [Trim(SubStr(raw, 1, p - 1)), Trim(SubStr(raw, p + 3))]
    return [raw, ""]
}

; ---------------- LANGUAGE ----------------
; Polish on a Polish Windows, English on any other, or the one from Language= in [settings] (MACROPAD_LANG wins, for tests).
PickLanguage(choice) {
    forced := EnvGet("MACROPAD_LANG")
    if (forced = "pl" || forced = "en")
        return forced
    if (choice = "pl" || choice = "en")
        return choice
    return (DllCall("GetUserDefaultUILanguage", "UShort") & 0x3FF) = 0x15 ? "pl" : "en"
}

; Every text on the screen goes through here; tests/check_texts.py fails when one of the languages is missing.
Tr(en, pl) => Lang = "pl" ? pl : en

; ---------------- VALIDATION ----------------
Validate(c) {
    errs := []
    if (c.Count = 0) {
        errs.Push(Format(Tr("profiles.ini not found or empty: {1}", "Nie ma pliku profiles.ini albo jest pusty: {1}"), ConfigPath))
        return errs
    }
    order := c.Has("settings") ? ListOf(c["settings"], "Order") : []
    if (order.Length = 0)
        errs.Push(Tr("[settings] Order is missing or empty", "[settings] Brakuje Order albo jest puste"))
    if (c.Has("settings") && c["settings"].Has("Hud")
        && !HasValue(["auto", "pinned", "off"], c["settings"]["Hud"]))
        errs.Push(Tr("[settings] Hud must be auto, pinned or off", "[settings] Hud musi mieć wartość auto, pinned albo off"))
    if (c.Has("settings") && c["settings"].Has("Theme")
        && !HasValue(["dark", "light", "glass", "compact"], c["settings"]["Theme"]))
        errs.Push(Tr("[settings] Theme must be dark, light, glass or compact", "[settings] Theme musi mieć wartość dark, light, glass albo compact"))
    if (c.Has("settings") && c["settings"].Has("HudSize")
        && !(RegExMatch(c["settings"]["HudSize"], "^\d+$") && c["settings"]["HudSize"] >= 50 && c["settings"]["HudSize"] <= 150))
        errs.Push(Tr("[settings] HudSize must be a percentage from 50 to 150", "[settings] HudSize musi być liczbą procent od 50 do 150"))
    if (c.Has("settings") && c["settings"].Has("AccentSource")
        && !HasValue(["profile", "app", "wallpaper"], c["settings"]["AccentSource"]))
        errs.Push(Tr("[settings] AccentSource must be profile, app or wallpaper", "[settings] AccentSource musi mieć wartość profile, app albo wallpaper"))
    if (c.Has("settings") && c["settings"].Has("Language")
        && !HasValue(["auto", "pl", "en"], c["settings"]["Language"]))
        errs.Push(Tr("[settings] Language must be auto, pl or en", "[settings] Language musi mieć wartość auto, pl albo en"))

    for name in order {
        if !c.Has(name) {
            errs.Push(Format(Tr("Profile '{1}' is listed in Order but has no [{1}] section", "Profil „{1}” jest w Order, ale nie ma sekcji [{1}]"), name))
            continue
        }
        sec := c[name]
        modes := ListOf(sec, "Modes")
        actions := 0
        for key, val in sec {
            if (key = "Modes" || key = "Commands" || key = "CommandMode")
                continue
            if (key = "Accent") {
                if !RegExMatch(val, "i)^#?[0-9a-f]{6}$")
                    errs.Push(Format(Tr("[{1}] Accent must look like #58a6ff", "[{1}] Accent musi wyglądać tak: #58a6ff"), name))
                continue
            }
            if (key = "Repeat") {
                for b in ListOf(sec, "Repeat")
                    if !HasValue(Buttons, b)
                        errs.Push(Format(Tr("[{1}] Repeat lists unknown button '{2}'", "[{1}] Repeat ma nieznany przycisk „{2}”"), name, b))
                continue
            }
            if (key = "KnobDiv" && !RegExMatch(val, "^[1-9]\d*$")) {
                errs.Push(Format(Tr("[{1}] KnobDiv must be a whole number >= 1", "[{1}] KnobDiv musi być liczbą całkowitą >= 1"), name))
                continue
            }
            if (key = "KnobAccel" && !RegExMatch(val, "^[01]$")) {
                errs.Push(Format(Tr("[{1}] KnobAccel must be 0 or 1", "[{1}] KnobAccel musi być 0 albo 1"), name))
                continue
            }
            if (key = "KnobDiv" || key = "KnobAccel")
                continue
            parts := SplitKey(key)
            if !HasValue(Buttons, parts[1]) {
                errs.Push(Format(Tr("[{1}] unknown button in '{2}' (use K1 K2 K3 L R C)", "[{1}] nieznany przycisk w „{2}” (są K1 K2 K3 L R C)"), name, key))
                continue
            }
            if (parts[2] != "" && !HasValue(modes, parts[2]) && !HasValue(ReservedModes, parts[2]))
                errs.Push(Format(Tr("[{1}] '{2}' uses mode '{3}' that is not listed in Modes", "[{1}] „{2}” używa trybu „{3}”, którego nie ma w Modes"), name, key, parts[2]))
            if (parts[2] = "Double" && !HasValue(["K1", "K2", "K3"], parts[1]))
                errs.Push(Format(Tr("[{1}] '{2}': only keys K1-K3 can have a Double action", "[{1}] „{2}”: akcję Double mogą mieć tylko klawisze K1-K3"), name, key))
            act := SplitLabel(val)[1]
            if (SubStr(act, 1, 4) = "seq:" && Trim(SubStr(act, 5)) = "")
                errs.Push(Format(Tr("[{1}] '{2}' has an empty seq:", "[{1}] „{2}” ma puste seq:"), name, key))
            if (SubStr(act, 1, 1) = "@" && !HasValue(Builtins, SubStr(act, 2)))
                errs.Push(Format(Tr("[{1}] '{2}' uses unknown built-in '{3}'", "[{1}] „{2}” używa nieznanej akcji wbudowanej „{3}”"), name, key, act))
            actions += 1
        }
        if (actions = 0)
            errs.Push(Format(Tr("[{1}] has no actions", "[{1}] nie ma żadnych akcji"), name))
        if (sec.Has("CommandMode")) {
            if !HasValue(modes, sec["CommandMode"])
                errs.Push(Format(Tr("[{1}] CommandMode '{2}' is not listed in Modes", "[{1}] CommandMode „{2}” nie ma w Modes"), name, sec["CommandMode"]))
            if (ListOf(sec, "Commands").Length = 0)
                errs.Push(Format(Tr("[{1}] CommandMode is set but Commands is empty", "[{1}] Jest CommandMode, ale Commands jest puste"), name))
        }
    }

    if c.Has("apps") {
        for exe, prof in c["apps"]
            if !HasValue(order, prof)
                errs.Push(Format(Tr("[apps] {1} points to unknown profile '{2}'", "[apps] {1} wskazuje nieznany profil „{2}”"), exe, prof))
    }
    return errs
}

; ---------------- SETTINGS ----------------
Setting(name, default := "") {
    if (Cfg.Has("settings") && Cfg["settings"].Has(name))
        return Cfg["settings"][name]
    return default
}

SettingBool(name, default) {
    v := StrLower(Setting(name, ""))
    if (v = "")
        return default
    return (v = "1" || v = "true" || v = "yes" || v = "on")
}

AccentOf(pname) {
    if (pname = Profile && ArtColor >= 0 && AlbumArt && Media.Count && HasVolume())
        return ArtColor
    if (pname = Profile && AccentSource != "profile" && GdipToken) {
        dyn := (AccentSource = "app") ? AppAccent() : WallAccent()
        if (dyn >= 0)
            return dyn
    }
    sec := Cfg[pname]
    if (sec.Has("Accent") && RegExMatch(sec["Accent"], "i)^#?([0-9a-f]{6})$", &m))
        return Integer("0x" m[1])
    idx := 1
    for i, n in ProfileOrder
        if (n = pname)
            idx := i
    return Integer("0x" Palette[Mod(idx - 1, Palette.Length) + 1])
}

; ---------------- MODES AND COMMANDS ----------------
ModeList(profile) => ListOf(Cfg[profile], "Modes")

CurrentMode(profile) {
    m := ModeList(profile)
    if (m.Length = 0)
        return ""
    idx := ModeIdx.Has(profile) ? ModeIdx[profile] : 1
    return m[idx]
}

CycleMode() {
    m := ModeList(Profile)
    if (m.Length = 0)
        return
    cur := ModeIdx.Has(Profile) ? ModeIdx[Profile] : 1
    ModeIdx[Profile] := Mod(cur, m.Length) + 1
    Beep(660)
    HudShow()
}

StepCommand(dir) {
    cmds := ListOf(Cfg[Profile], "Commands")
    if (cmds.Length = 0)
        return
    cur := CmdIdx.Has(Profile) ? CmdIdx[Profile] : 1
    CmdIdx[Profile] := Mod(cur - 1 + dir + cmds.Length, cmds.Length) + 1
    HudShow()
}

CurrentCommand() {
    cmds := ListOf(Cfg[Profile], "Commands")
    if (cmds.Length = 0)
        return ""
    return cmds[CmdIdx.Has(Profile) ? CmdIdx[Profile] : 1]
}

; The selected command, but only while the profile is in its CommandMode.
ShownCommand() {
    sec := Cfg[Profile]
    if (sec.Has("CommandMode") && sec["CommandMode"] = CurrentMode(Profile))
        return CurrentCommand()
    return ""
}

SendCommand() {
    cmd := CurrentCommand()
    if (cmd = "")
        return
    SendText(cmd)
    Send("{Enter}")
}

; ---------------- ACTIONS ----------------
ActiveExe() {
    if (PreviewExe != "")
        return PreviewExe
    try
        return WinGetProcessName("A")
    catch
        return ""
}

; Most specific wins: BTN.mode@exe > BTN@exe > BTN.mode > BTN
Lookup(profile, btn, mode, exe) {
    sec := Cfg[profile]
    cands := []
    if Shifted {
        if (exe != "")
            cands.Push(btn ".Shift@" exe)
        cands.Push(btn ".Shift")
    }
    if (mode != "" && exe != "")
        cands.Push(btn "." mode "@" exe)
    if (exe != "")
        cands.Push(btn "@" exe)
    if (mode != "")
        cands.Push(btn "." mode)
    cands.Push(btn)
    for k in cands
        if sec.Has(k)
            return sec[k]
    return ""
}

PrettyKeys(s) {
    names := Map("Media_Prev", Tr("Prev", "Wstecz"), "Media_Play_Pause", Tr("Play / Pause", "Graj / pauza"), "Media_Next", Tr("Next", "Dalej"),
                 "Volume_Down", Tr("Vol −", "Ciszej"), "Volume_Up", Tr("Vol +", "Głośniej"), "Volume_Mute", Tr("Mute", "Wycisz"),
                 "Left", "←", "Right", "→", "Up", "↑", "Down", "↓", "PgUp", "PgUp", "PgDn", "PgDn")
    mods := ""
    i := 1
    while (i <= StrLen(s)) {
        ch := SubStr(s, i, 1)
        if (ch = "^")
            mods .= "Ctrl+"
        else if (ch = "!")
            mods .= "Alt+"
        else if (ch = "+")
            mods .= "Shift+"
        else if (ch = "#")
            mods .= "Win+"
        else
            break
        i += 1
    }
    rest := SubStr(s, i)
    if (SubStr(rest, 1, 1) = "{" && RegExMatch(rest, "^\{([^}]+)\}", &m))
        return mods (names.Has(m[1]) ? names[m[1]] : m[1])
    return mods StrUpper(rest)
}

AutoLabel(action) {
    if (action = "" || action = "-")
        return ""
    if (action = "@cycle-mode")
        return Tr("Mode", "Tryb")
    if (action = "@next-profile")
        return Tr("Next profile", "Nast. profil")
    if (action = "@cmd-send")
        return Tr("Send cmd", "Wyślij")
    if (action = "@cmd-next" || action = "@cmd-prev")
        return Tr("Cmd", "Polecenie")
    if (SubStr(action, 1, 4) = "seq:")
        return Tr("Sequence", "Sekwencja")
    if (SubStr(action, 1, 5) = "text:")
        return SubStr(action, 6)
    if (SubStr(action, 1, 4) = "run:") {
        SplitPath(SubStr(action, 5), &nm)
        return nm
    }
    if (SubStr(action, 1, 5) = "send:")
        return PrettyKeys(SubStr(action, 6))
    return PrettyKeys(action)
}

LabelRaw(btn) {
    parts := SplitLabel(Lookup(Profile, btn, CurrentMode(Profile), ActiveExe()))
    lbl := (parts[2] != "") ? parts[2] : AutoLabel(parts[1])
    return StrReplace(lbl, "{cmd}", CurrentCommand())
}

; Label text without a leading "[icon]" tag.
LabelFor(btn) {
    raw := LabelRaw(btn)
    return RegExMatch(raw, "^\[(\w+)\]\s*(.*)$", &m) ? m[2] : raw
}

; Name of the built-in vector icon given as "[mic] Mute" ("" if none or unknown).
IconFor(btn) {
    if (RegExMatch(LabelRaw(btn), "^\[(\w+)\]", &m) && Icons.Has(m[1]))
        return m[1]
    return ""
}

; ---- now playing (title, artist, progress) from the Windows media session, read by a small PowerShell helper ----
MediaEnsure() {
    global MediaPid, MediaUsedT
    MediaUsedT := A_TickCount
    if (MediaPid && ProcessExist(MediaPid))
        return
    try {
        FileInstall("scripts\media-helper.ps1", A_Temp "\macropad-media-helper.ps1", 1)
        FileDelete(MediaFile)
    }
    try FileAppend("", MediaFile ".active")
    try Run('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' A_Temp '\macropad-media-helper.ps1" -Out "' MediaFile '" -Parent ' ProcessExist(), , "Hide", &MediaPid)
    SetTimer(MediaIdle, 30000)
}

MediaIdle() {
    if (A_TickCount - MediaUsedT > 120000) {   ; nobody looked at the Media profile for two minutes
        MediaKill()
        SetTimer(MediaIdle, 0)
    }
}

MediaKill(*) {
    global MediaPid, Media, MediaRaw
    if MediaPid {
        try ProcessClose(MediaPid)
        MediaPid := 0
    }
    Media := Map()
    MediaRaw := ""
}

MediaRead() {
    global Media, MediaRaw, MediaTick, MediaChk, MediaTouch
    if (A_TickCount - MediaChk < 350)
        return
    MediaChk := A_TickCount
    if (A_TickCount - MediaTouch > 2000) {     ; tells the helper to poll every second
        MediaTouch := A_TickCount
        try FileSetTime(A_Now, MediaFile ".active")
    }
    raw := ""
    try {
        if (DateDiff(A_Now, FileGetTime(MediaFile, "M"), "Seconds") > 12) {
            Media := Map()                     ; stale file: the helper is gone
            MediaRaw := ""
            return
        }
        raw := FileRead(MediaFile, "UTF-8")
    } catch {
        Media := Map()
        return
    }
    if (raw = MediaRaw)
        return
    MediaRaw := raw
    MediaTick := A_TickCount
    m := Map()
    Loop Parse raw, "`n", "`r" {
        p := InStr(A_LoopField, "=")
        if p
            m[SubStr(A_LoopField, 1, p - 1)] := SubStr(A_LoopField, p + 1)
    }
    Media := m
    av := m.Has("art") ? Integer(m["art"]) : 0
    if (av != ArtVer)
        ArtLoad(av)
}

; the cover written by media-helper.ps1: square-cropped copy in memory, plus its dominant colour
ArtLoad(ver) {
    global ArtBmp, ArtVer, ArtColor
    ArtVer := ver
    if ArtBmp {
        DllCall("gdiplus\GdipDisposeImage", "Ptr", ArtBmp)
        ArtBmp := 0
    }
    ArtColor := -1
    if (ver <= 0 || !GdipToken || !AlbumArt)
        return
    try {
        src := 0
        DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", MediaFile ".art", "Ptr*", &src)
        if !src
            return
        iw := 0
        ih := 0
        DllCall("gdiplus\GdipGetImageWidth", "Ptr", src, "UInt*", &iw)
        DllCall("gdiplus\GdipGetImageHeight", "Ptr", src, "UInt*", &ih)
        side := Min(iw, ih)
        dst := 0
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 96, "Int", 96, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &dst)
        gr := 0
        DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", dst, "Ptr*", &gr)
        DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", gr, "Int", 7)
        DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", gr, "Ptr", src, "Int", 0, "Int", 0, "Int", 96, "Int", 96, "Int", (iw - side) // 2, "Int", (ih - side) // 2, "Int", side, "Int", side, "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0)
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", src)
        ArtBmp := dst
        ArtColor := SampleColor(dst)
        if (ArtColor >= 0) {             ; grey covers say nothing: keep the profile colour
            cr := (ArtColor >> 16) & 255, cg := (ArtColor >> 8) & 255, cb := ArtColor & 255
            if ((Max(cr, cg, cb) - Min(cr, cg, cb)) < 40)
                ArtColor := -1
        }
    }
}

; rounded cover thumbnail: the 96 px copy as a texture brush
DrawArt(x, y, size, r) {
    path := RoundPath(x, y, size, size, r)
    br := 0
    DllCall("gdiplus\GdipCreateTexture", "Ptr", ArtBmp, "Int", 0, "Ptr*", &br)
    DllCall("gdiplus\GdipScaleTextureTransform", "Ptr", br, "Float", size / 96, "Float", size / 96, "Int", 0)
    DllCall("gdiplus\GdipTranslateTextureTransform", "Ptr", br, "Float", x, "Float", y, "Int", 1)
    DllCall("gdiplus\GdipFillPath", "Ptr", HudG, "Ptr", br, "Ptr", path)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
    StrokeRound(Col(0x22, 0xFFFFFF), 1, x, y, size, size, r)
    DllCall("gdiplus\GdipDeletePath", "Ptr", path)
}
NowPlaying() {
    if (Media.Count = 0 || !Media.Has("state"))
        return false
    if (Media["state"] != "Playing" && Media["state"] != "Paused")
        return false
    return HasVolume() && Media.Has("title") && Media["title"] != ""
}

MediaPos() {
    pos := Media.Has("pos") ? Number(Media["pos"]) : 0
    dur := Media.Has("dur") ? Number(Media["dur"]) : 0
    if (Media["state"] = "Playing")
        pos += (A_TickCount - MediaTick) / 1000
    if (dur > 0 && pos > dur)
        pos := dur
    return pos
}

FmtTime(sec) {
    sec := Integer(sec)
    return Format("{}:{:02}", sec // 60, Mod(sec, 60))
}

FitText(text, px, maxW, style := 0, fam := "") {
    w := TextW(text, px, style, fam)
    if (w <= maxW)
        return text
    text := SubStr(text, 1, Max(1, Floor(StrLen(text) * maxW / w)))
    while (StrLen(text) > 1 && TextW(text "…", px, style, fam) > maxW)
        text := SubStr(text, 1, StrLen(text) - 1)
    return RTrim(text) "…"
}

HasVolume() {
    mode := CurrentMode(Profile)
    exe := ActiveExe()
    return InStr(Lookup(Profile, "L", mode, exe), "Volume_") || InStr(Lookup(Profile, "R", mode, exe), "Volume_")
}

Builtin(name) {
    switch name {
        case "cycle-mode":   CycleMode()
        case "next-profile": NextProfile()
        case "cmd-next":     StepCommand(1)
        case "cmd-prev":     StepCommand(-1)
        case "cmd-send":     SendCommand()
    }
}

Execute(raw) {
    action := SplitLabel(raw)[1]
    if (action = "" || action = "-")
        return
    if (SubStr(action, 1, 1) = "@") {
        Builtin(SubStr(action, 2))
    } else if (SubStr(action, 1, 4) = "seq:") {
        for step in StrSplit(SubStr(action, 5), ";;")
            if (Trim(step) != "")
                Execute(Trim(step))
    } else if (SubStr(action, 1, 5) = "wait:") {
        Sleep(Integer(SubStr(action, 6)))
    } else if (SubStr(action, 1, 5) = "text:") {
        SendText(SubStr(action, 6))
    } else if (SubStr(action, 1, 4) = "run:") {
        try Run(SubStr(action, 5))
    } else if (SubStr(action, 1, 5) = "send:") {
        Send(SubStr(action, 6))
    } else {
        Send(action)
    }
}

FireAction(btn, action) {
    if Debug
        Toast(btn " → " SplitLabel(action)[1])
    LogAction(btn, action)
    NoteToggle(btn)
    HudFlash(btn)
    Execute(action)
    SetTimer(HudRefresh, -60)
    SetTimer(HudRefresh2, -250)
}

; last actions for the diagnostic report (the content of text: actions is never logged)
LogAction(btn, action) {
    act := SplitLabel(action)[1]
    if (SubStr(act, 1, 5) = "text:")
        act := "text:…"
    ActionLog.Push(FormatTime(, "HH:mm:ss") "  " Profile "/" CurrentMode(Profile) "  " btn "  [" ActiveExe() "]  " act)
    if (ActionLog.Length > 30)
        ActionLog.RemoveAt(1)
}

ProfSetting(name, default) {
    if (Cfg.Has(Profile) && Cfg[Profile].Has(name))
        return Cfg[Profile][name]
    return Setting(name, default)
}

; Knob tick: optional sensitivity (KnobDiv = ticks per action) and acceleration (KnobAccel=1).
KnobFire(btn) {
    div := Max(1, Integer(ProfSetting("KnobDiv", "1")))
    accel := (ProfSetting("KnobAccel", "0") = "1")
    maxN := Max(1, Integer(Setting("KnobAccelMax", "4")))
    now := A_TickCount
    gap := now - (KnobLast.Has(btn) ? KnobLast[btn] : 0)
    KnobLast[btn] := now
    KnobAcc[btn = "L" ? "R" : "L"] := 0            ; a direction change restarts the count
    KnobRapid[btn] := (gap < 110) ? (KnobRapid.Has(btn) ? KnobRapid[btn] : 0) + 1 : 0
    KnobAcc[btn] := (KnobAcc.Has(btn) ? KnobAcc[btn] : 0) + 1
    if (KnobAcc[btn] < div)
        return
    KnobAcc[btn] := 0
    action := Lookup(Profile, btn, CurrentMode(Profile), ActiveExe())
    FireAction(btn, action)
    act := SplitLabel(action)[1]
    if (accel && SubStr(act, 1, 1) != "@" && SubStr(act, 1, 4) != "seq:") {
        Loop Min(maxN, 1 + KnobRapid[btn] // 3) - 1
            Execute(action)
    }
}

FireSingle(btn) {
    PendingTap.Delete(btn)
    FireAction(btn, Lookup(Profile, btn, CurrentMode(Profile), ActiveExe()))
}

; A "Double" action for a key, if the profile defines one (keys K1-K3 only).
DoubleOf(btn) {
    sec := Cfg[Profile]
    for k in [btn ".Double@" ActiveExe(), btn ".Double"]
        if sec.Has(k)
            return sec[k]
    return ""
}

Press(btn) {
    global ShiftUsed
    if Shifted
        ShiftUsed := true
    if (btn = "L" || btn = "R") {
        KnobFire(btn)
        return
    }
    dbl := (Shifted || !HasValue(["K1", "K2", "K3"], btn)) ? "" : DoubleOf(btn)
    if (dbl = "") {
        FireAction(btn, Lookup(Profile, btn, CurrentMode(Profile), ActiveExe()))
        return
    }
    ; this key has a double-tap action: wait briefly for a second press
    if PendingTap.Has(btn) {
        SetTimer(PendingTap[btn], 0)
        PendingTap.Delete(btn)
        FireAction(btn, dbl)
        return
    }
    fn := FireSingle.Bind(btn)
    PendingTap[btn] := fn
    SetTimer(fn, -DoubleMs)
}

; A hotkey key is blocked from the system, so GetKeyState / KeyWait report it as
; already released. The release is tracked explicitly through "<key> up" hotkeys.
OnRelease(physKey, *) {
    KeyUpCount[physKey] += 1
}

OnPress(physKey, btn, *) {
    global Shifted, ShiftUsed
    if (btn = "C") {
        ; Critical: an instant press+release must not slip past the snapshot below.
        Critical
        upAtStart := KeyUpCount[physKey]
        Critical "Off"
        ; Hold the knob: a ring fills up, then the next profile is selected.
        start := A_TickCount
        HudShow()
        while (KeyUpCount[physKey] = upAtStart) {
            t := A_TickCount - start
            if (t >= LongPressMs) {
                ; Held long enough: the Shift layer is active until release.
                ; Released without pressing anything -> next profile.
                HudProgress(0)
                Shifted := true
                ShiftUsed := false
                Beep(1100)
                HudShow()
                while (KeyUpCount[physKey] = upAtStart && A_TickCount - start < 15000)
                    Sleep(25)
                Shifted := false
                if !ShiftUsed
                    NextProfile()
                else
                    HudShow()
                return
            }
            HudProgress(t / LongPressMs)
            Sleep(25)
        }
        HudProgress(0)
    }
    if (btn != "L" && btn != "R" && HasValue(ListOf(Cfg[Profile], "Repeat"), btn)) {
        RepeatLoop(physKey, btn)
        return
    }
    Press(btn)
}

; "Repeat=K1,K2" in a profile: the action repeats while the key is held.
RepeatLoop(physKey, btn) {
    if (Holding.Has(btn) && Holding[btn])
        return                                   ; typematic repeats of the held key
    Holding[btn] := true
    Critical
    upAtStart := KeyUpCount[physKey]
    Critical "Off"
    Press(btn)
    t0 := A_TickCount
    last := t0
    delay := RepeatDelay
    while (KeyUpCount[physKey] = upAtStart && A_TickCount - t0 < 30000) {
        if (A_TickCount - last >= delay) {
            Press(btn)
            last := A_TickCount
            delay := RepeatMs
        }
        Sleep(15)
    }
    Holding[btn] := false
}

; ---------------- PROFILES ----------------
Beep(freq) {
    if SoundOn
        try SoundBeep(freq, 30)
}

SetProfile(name, auto := false) {
    global Profile, AutoReturn
    if !auto
        AutoReturn := ""
    Profile := name
    Beep(880)
    SaveState()
    HudShow()
    UpdateTray()
}

NextProfile() {
    i := 0
    for idx, n in ProfileOrder
        if (n = Profile)
            i := idx
    SetProfile(ProfileOrder[Mod(i, ProfileOrder.Length) + 1])
}

AutoCheck() {
    global LastExe, AutoReturn
    if (!AutoSwitch || !Cfg.Has("apps"))
        return
    exe := ActiveExe()
    if (exe = "" || exe = LastExe || HasValue(IgnoreExes, exe))
        return
    LastExe := exe
    if Cfg["apps"].Has(exe) {
        if (Profile != Cfg["apps"][exe]) {
            if (AutoReturn = "")
                AutoReturn := Profile       ; remember where we came from
            SetProfile(Cfg["apps"][exe], true)
        }
    } else if (AutoReturn != "") {
        back := AutoReturn                  ; left the app: go back
        AutoReturn := ""
        SetProfile(back, true)
    }
}

; ---------------- STATE ----------------
SaveState() {
    try FileDelete(StatePath)
    try FileAppend(Profile "`n" (AutoSwitch ? "1" : "0") "`n" HudMode "`n" Theme "`n" AccentSource "`n" HudSize "`n" HudX "`n" HudY "`n", StatePath, "UTF-8-RAW")
}

LoadState() {
    global Profile, AutoSwitch, HudMode, Theme, AccentSource, HudSize, HudX, HudY
    if !FileExist(StatePath)
        return
    lines := StrSplit(FileRead(StatePath, "UTF-8"), "`n", "`r")
    if (lines.Length >= 1 && HasValue(ProfileOrder, lines[1]))
        Profile := lines[1]
    if (lines.Length >= 2 && lines[2] != "")
        AutoSwitch := (lines[2] = "1")
    if (lines.Length >= 3 && HasValue(["auto", "pinned", "off"], lines[3]))
        HudMode := lines[3]
    if (lines.Length >= 4 && HasValue(["dark", "light", "glass", "compact"], lines[4]))
        Theme := lines[4]
    if (lines.Length >= 5 && HasValue(["profile", "app", "wallpaper"], lines[5]))
        AccentSource := lines[5]
    if (lines.Length >= 6 && RegExMatch(lines[6], "^\d+$") && lines[6] >= 50 && lines[6] <= 150)
        HudSize := Integer(lines[6])
    if (lines.Length >= 8 && RegExMatch(lines[7], "^-?\d+$") && RegExMatch(lines[8], "^-?\d+$")) {
        Loop MonitorGetCount() {                        ; ignore a saved spot that is no longer on any screen
            MonitorGet(A_Index, &ml, &mt, &mr, &mb)
            if (lines[7] >= ml - 40 && lines[7] < mr - 40 && lines[8] >= mt - 40 && lines[8] < mb - 40) {
                HudX := Integer(lines[7])
                HudY := Integer(lines[8])
                break
            }
        }
    }
}

; ---------------- TOAST (errors and debug only) ----------------
Toast(text) {
    global ToastGui
    if IsObject(ToastGui)
        ToastGui.Destroy()
    ToastGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 +E0x20")
    ToastGui.BackColor := "202124"
    ToastGui.SetFont("s14 cWhite", "Segoe UI")
    ToastGui.MarginX := 20
    ToastGui.MarginY := 12
    ToastGui.AddText(, text)
    ToastGui.Show("NoActivate Center y80")
    SetTimer(ToastHide, -1800)
}

ToastHide() {
    global ToastGui
    if IsObject(ToastGui) {
        ToastGui.Destroy()
        ToastGui := ""
    }
}

; ============================================================
;  HUD  (GDI+ layered window: per-pixel alpha, shadow, fade)
; ============================================================
Col(a, rgb) => (a << 24) | rgb

Lerp(c1, c2, t) {
    r := Round(((c1 >> 16) & 255) * (1 - t) + ((c2 >> 16) & 255) * t)
    g := Round(((c1 >> 8) & 255) * (1 - t) + ((c2 >> 8) & 255) * t)
    b := Round((c1 & 255) * (1 - t) + (c2 & 255) * t)
    return (r << 16) | (g << 8) | b
}

HudInit(createWindow := true) {
    global GdipToken, HudGui, HudHwnd, HudScale
    if !DllCall("GetModuleHandle", "Str", "gdiplus", "Ptr")
        DllCall("LoadLibrary", "Str", "gdiplus")
    si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
    NumPut("UInt", 1, si, 0)
    token := 0
    DllCall("gdiplus\GdiplusStartup", "Ptr*", &token, "Ptr", si, "Ptr", 0)
    GdipToken := token
    if createWindow {
        HudScale := A_ScreenDPI / 96 * HudSize / 100
        ; no click-through style: transparent pixels of the layered window still let clicks pass,
        ; the panel itself can be dragged (left button) and reset (right button)
        HudGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x08000000")
        OnMessage(0x201, HudMouse)     ; WM_LBUTTONDOWN
        OnMessage(0x205, HudMouse)     ; WM_RBUTTONUP
        OnMessage(0x232, HudMouse)     ; WM_EXITSIZEMOVE
        HudGui.Show("NA x-32000 y-32000 w1 h1")
        HudHwnd := HudGui.Hwnd
    }
}

HudFreeSurface() {
    global HudHdc, HudBmp, HudOldBmp, HudG, HudBits
    global HudImg
    if HudG
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", HudG)
    if HudImg
        DllCall("gdiplus\GdipDisposeImage", "Ptr", HudImg)
    HudImg := 0
    if HudHdc {
        DllCall("SelectObject", "Ptr", HudHdc, "Ptr", HudOldBmp)
        DllCall("DeleteObject", "Ptr", HudBmp)
        DllCall("DeleteDC", "Ptr", HudHdc)
    }
    HudG := 0, HudHdc := 0, HudBmp := 0, HudBits := 0
}

HudEnsureSurface(w, h) {
    global HudHdc, HudBmp, HudOldBmp, HudG, HudBits, HudSW, HudSH
    if (HudHdc && w = HudSW && h = HudSH)
        return
    HudFreeSurface()
    hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    bi := Buffer(40, 0)
    NumPut("UInt", 40, bi, 0)
    NumPut("Int", w, bi, 4)
    NumPut("Int", -h, bi, 8)
    NumPut("UShort", 1, bi, 12)
    NumPut("UShort", 32, bi, 14)
    bits := 0
    hbm := DllCall("CreateDIBSection", "Ptr", hdc, "Ptr", bi, "UInt", 0, "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
    old := DllCall("SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr")
    g := 0
    ; draw straight into the DIB as premultiplied ARGB (what UpdateLayeredWindow wants): much faster than through the DC
    global HudImg
    img := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", w * 4, "Int", 0xE200B, "Ptr", bits, "Ptr*", &img)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", img, "Ptr*", &g)
    HudImg := img
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", g, "Int", 4)
    DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", g, "Int", 4)
    HudHdc := hdc
    HudBmp := hbm
    HudOldBmp := old
    HudG := g
    HudBits := bits
    HudSW := w
    HudSH := h
}

; ---- GDI+ primitives ----
GBrush(argb) {
    b := 0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", argb, "Ptr*", &b)
    return b
}

GPen(argb, width) {
    p := 0
    DllCall("gdiplus\GdipCreatePen1", "UInt", argb, "Float", width, "Int", 2, "Ptr*", &p)
    DllCall("gdiplus\GdipSetPenStartCap", "Ptr", p, "Int", 2)
    DllCall("gdiplus\GdipSetPenEndCap", "Ptr", p, "Int", 2)
    DllCall("gdiplus\GdipSetPenLineJoin", "Ptr", p, "Int", 2)
    return p
}

RoundPath(x, y, w, h, r) {
    path := 0
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path)
    d := r * 2
    DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x, "Float", y, "Float", d, "Float", d, "Float", 180, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x + w - d, "Float", y, "Float", d, "Float", d, "Float", 270, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x + w - d, "Float", y + h - d, "Float", d, "Float", d, "Float", 0, "Float", 90)
    DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x, "Float", y + h - d, "Float", d, "Float", d, "Float", 90, "Float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", path)
    return path
}

FillRound(argb, x, y, w, h, r) {
    path := RoundPath(x, y, w, h, r)
    br := GBrush(argb)
    DllCall("gdiplus\GdipFillPath", "Ptr", HudG, "Ptr", br, "Ptr", path)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
    DllCall("gdiplus\GdipDeletePath", "Ptr", path)
}

FillRoundGrad(argb1, argb2, x, y, w, h, r) {
    path := RoundPath(x, y, w, h, r)
    p1 := Buffer(8)
    p2 := Buffer(8)
    NumPut("Float", x, p1, 0)
    NumPut("Float", y, p1, 4)
    NumPut("Float", x, p2, 0)
    NumPut("Float", y + h, p2, 4)
    br := 0
    DllCall("gdiplus\GdipCreateLineBrush", "Ptr", p1, "Ptr", p2, "UInt", argb1, "UInt", argb2, "Int", 0, "Ptr*", &br)
    DllCall("gdiplus\GdipFillPath", "Ptr", HudG, "Ptr", br, "Ptr", path)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
    DllCall("gdiplus\GdipDeletePath", "Ptr", path)
}

; left-to-right gradient inside a rounded rectangle
FillRoundGradH(argb1, argb2, x, y, w, h, r, gx1, gx2) {
    path := RoundPath(x, y, w, h, r)
    p1 := Buffer(8)
    p2 := Buffer(8)
    NumPut("Float", gx1, "Float", y, p1)
    NumPut("Float", gx2, "Float", y, p2)
    br := 0
    DllCall("gdiplus\GdipCreateLineBrush", "Ptr", p1, "Ptr", p2, "UInt", argb1, "UInt", argb2, "Int", 3, "Ptr*", &br)   ; 3 = mirrored: no seam at the ends
    DllCall("gdiplus\GdipFillPath", "Ptr", HudG, "Ptr", br, "Ptr", path)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
    DllCall("gdiplus\GdipDeletePath", "Ptr", path)
}

; the pill's own backdrop: light in the profile (or cover) colour from both ends, halos behind the cover and the knob
PillGlow(x, y, w, h, r, accent, light) {
    s := HudScale
    none := accent & 0xFFFFFF
    FillRoundGradH(Col(light ? 0x34 : 0x46, accent), none, x, y, w, h, r, x, x + w * 0.62)
    FillRoundGradH(none, Col(light ? 0x1C : 0x2C, accent), x, y, w, h, r, x + w * 0.62, x + w)
    for hx in [x + 24 * s, x + w - 70 * s]                   ; soft halos: thin rings of low alpha add up to a glow
        Loop 6
            FillCircle(Col(light ? 0x07 : 0x0A, accent), hx, y + h / 2, h / 2 - (A_Index - 1) * 3.4 * s)
    loop 3 {                                                  ; faint arcs spreading from the cover, like sound
        rr := (26 + A_Index * 17) * s
        StrokeArc(Col(0x26 - A_Index * 8, accent), 1.3 * s, x + 24 * s, y + h / 2, rr, -21, 42)
    }
}

; the open panel's backdrop: the profile (or cover) colour washes in from both sides, halos sit behind the profile
; dot and the knob, and rings spread from the knob.
PanelGlow(x, y, w, h, r, accent, light) {
    s := HudScale
    none := accent & 0xFFFFFF
    a := (v) => Round(v * (light ? 0.7 : 1))
    path := RoundPath(x, y, w, h, r)
    DllCall("gdiplus\GdipSetClipPath", "Ptr", HudG, "Ptr", path, "Int", 0)
    FillRoundGradH(Col(a(0x34), accent), none, x, y, w, h, r, x, x + w * 0.58)
    FillRoundGradH(none, Col(a(0x26), accent), x, y, w, h, r, x + w * 0.52, x + w)
    kx := x + 369 * s
    ky := y + 92 * s
    for halo in [[x + 28 * s, y + 36 * s, 74 * s], [kx, ky, 92 * s]]
        Loop 10
            FillCircle(Col(a(0x05), accent), halo[1], halo[2], halo[3] * (1 - (A_Index - 1) / 10))
    for i, rr in [64, 90, 122, 160]
        StrokeCircle(Col(a(0x24 - i * 6), accent), 1.2 * s, kx, ky, rr * s)
    DllCall("gdiplus\GdipResetClip", "Ptr", HudG)
    DllCall("gdiplus\GdipDeletePath", "Ptr", path)
}

; The backdrop of the open panel or of the pill, painted once and then copied: shadow, panel, colour wash.
BgLayer(kind, pw, ph, accent) {
    global HudG, BgCache
    s := HudScale
    M := 16 * s
    key := kind "|" Round(pw) "|" Round(ph) "|" accent "|" Theme "|" s
    if BgCache.Has(key)
        return BgCache[key]
    if (BgCache.Count >= 12) {
        for k, old in BgCache
            DllCall("gdiplus\GdipDisposeImage", "Ptr", old.img)
        BgCache.Clear()
    }
    w := Ceil(pw + 2 * M)
    h := Ceil(ph + 2 * M)
    img := 0
    g := 0
    pix := Buffer(w * h * 4, 0)                  ; our own pixels, so that a frame can copy them in one go
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", w, "Int", h, "Int", w * 4, "Int", 0xE200B, "Ptr", pix, "Ptr*", &img)
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", img, "Ptr*", &g)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", g, "Int", 4)
    surface := HudG
    HudG := g
    light := (Theme = "light")
    panelC := light ? 0xF3F5F8 : (Theme = "glass" ? 0x0B0E13 : 0x11151B)
    panelA := (Theme = "glass") ? 0xB0 : 0xF2
    r := (kind = "pill") ? ph / 2 : 18 * s
    Loop 8 {                                    ; shadow
        grow := (9 - A_Index) * 1.6 * s
        FillRound(Col(light ? 7 : 9, 0), M - grow, M - grow + 5 * s, pw + 2 * grow, ph + 2 * grow, r + grow)
    }
    gl := (Theme = "glass") ? 0.16 : (light ? 0.0 : 0.035)     ; a soft light from the top
    FillRoundGrad(Col(panelA, Lerp(panelC, light ? 0x000000 : 0xFFFFFF, gl)), Col(panelA, panelC), M, M, pw, ph, r)
    if (kind = "pill")
        PillGlow(M, M, pw, ph, r, accent, light)
    else
        PanelGlow(M, M, pw, ph, r, accent, light)
    if (Theme = "glass")
        HLine(Col(0x50, 0xFFFFFF), 1 * s, M + r, M + pw - r, M + 1 * s)
    HudG := surface
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", g)
    return BgCache[key] := { img: img, w: w, h: h, pix: pix }
}

; copy a backdrop into a rectangle of the surface (scaled while the panel is morphing), optionally faded
BgDraw(layer, x, y, w, h, alpha := 1.0) {
    x := Round(x)
    y := Round(y)
    ; same size, nothing underneath: plain memory copy (ten times faster than drawing the image)
    if (alpha = 1 && HudBackdrop = 0 && Abs(w - layer.w) < 1.5 && Abs(h - layer.h) < 1.5 && x >= 0 && y >= 0) {
        cw := Min(layer.w, HudSW - x)
        ch := Min(layer.h, HudSH - y)
        if (cw = HudSW && layer.w = HudSW)
            DllCall("RtlMoveMemory", "Ptr", HudBits + y * HudSW * 4, "Ptr", layer.pix, "UPtr", cw * ch * 4)
        else
            Loop ch
                DllCall("RtlMoveMemory", "Ptr", HudBits + ((y + A_Index - 1) * HudSW + x) * 4, "Ptr", layer.pix.Ptr + (A_Index - 1) * layer.w * 4, "UPtr", cw * 4)
        return
    }
    attr := 0
    if (alpha < 1) {
        DllCall("gdiplus\GdipCreateImageAttributes", "Ptr*", &attr)
        m := Buffer(100, 0)
        for i, v in [1, 1, 1, alpha, 1]
            NumPut("Float", v, m, (i - 1) * 24)
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "Ptr", attr, "Int", 0, "Int", 1, "Ptr", m, "Ptr", 0, "Int", 0)
    }
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", HudG, "Int", 5)      ; nearest: only seen for a moment, while morphing
    DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", HudG, "Ptr", layer.img, "Int", x, "Int", y, "Int", Round(w), "Int", Round(h)
        , "Int", 0, "Int", 0, "Int", layer.w, "Int", layer.h, "Int", 2, "Ptr", attr, "Ptr", 0, "Ptr", 0)
    if attr
        DllCall("gdiplus\GdipDisposeImageAttributes", "Ptr", attr)
}

HLine(argb, width, x1, x2, y) {
    pen := GPen(argb, width)
    DllCall("gdiplus\GdipDrawLine", "Ptr", HudG, "Ptr", pen, "Float", x1, "Float", y, "Float", x2, "Float", y)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
}

; press spring: 1 right at the press, swings slightly past 0 on the way back
PressD(btn) {
    if !FlashT.Has(btn)
        return 0.0
    t := (A_TickCount - FlashT[btn]) / 420
    if (t <= 0)
        return 1.0
    return (t >= 1) ? 0.0 : Exp(-6 * t) * Cos(13 * t)
}

StrokeRound(argb, width, x, y, w, h, r) {
    path := RoundPath(x, y, w, h, r)
    pen := GPen(argb, width)
    DllCall("gdiplus\GdipDrawPath", "Ptr", HudG, "Ptr", pen, "Ptr", path)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
    DllCall("gdiplus\GdipDeletePath", "Ptr", path)
}

FillCircle(argb, cx, cy, r) {
    br := GBrush(argb)
    DllCall("gdiplus\GdipFillEllipse", "Ptr", HudG, "Ptr", br, "Float", cx - r, "Float", cy - r, "Float", r * 2, "Float", r * 2)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

StrokeCircle(argb, width, cx, cy, r) {
    pen := GPen(argb, width)
    DllCall("gdiplus\GdipDrawEllipse", "Ptr", HudG, "Ptr", pen, "Float", cx - r, "Float", cy - r, "Float", r * 2, "Float", r * 2)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
}

StrokeArc(argb, width, cx, cy, r, start, sweep) {
    pen := GPen(argb, width)
    DllCall("gdiplus\GdipDrawArc", "Ptr", HudG, "Ptr", pen, "Float", cx - r, "Float", cy - r, "Float", r * 2, "Float", r * 2, "Float", start, "Float", sweep)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
}

GFont(name, px, style) {
    key := name "|" Round(px, 1) "|" style
    if FontCache.Has(key)
        return FontCache[key]
    fam := 0
    font := 0
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", name, "Ptr", 0, "Ptr*", &fam)
    if !fam
        DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Segoe UI", "Ptr", 0, "Ptr*", &fam)
    DllCall("gdiplus\GdipCreateFont", "Ptr", fam, "Float", px, "Int", style, "Int", 2, "Ptr*", &font)
    FontCache[key] := font
    return font
}

GFmt(align, valign, flags := 0) {
    key := align "|" valign "|" flags
    if FmtCache.Has(key)
        return FmtCache[key]
    fmt := 0
    DllCall("gdiplus\GdipCreateStringFormat", "Int", flags, "Int", 0, "Ptr*", &fmt)
    DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", fmt, "Int", align)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", fmt, "Int", valign)
    DllCall("gdiplus\GdipSetStringFormatTrimming", "Ptr", fmt, "Int", 3)
    FmtCache[key] := fmt
    return fmt
}

; Windows 11 ships Segoe UI Variable (optical sizes); older systems fall back to Segoe UI
UIFont(semi := false) {
    global FontRegular, FontSemi
    if (FontRegular = "") {
        FontRegular := "Segoe UI"
        FontSemi := "Segoe UI Semibold"
        for pair in [["Segoe UI Variable Text", "Segoe UI Variable Display Semibold"]] {
            a := 0
            b := 0
            DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", pair[1], "Ptr", 0, "Ptr*", &a)
            DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", pair[2], "Ptr", 0, "Ptr*", &b)
            if (a && b) {
                FontRegular := pair[1]
                FontSemi := pair[2]
            }
        }
    }
    return semi ? FontSemi : FontRegular
}

; Digits in cells of equal width, so a changing number does not make the text around it jump.
; real advance of a character: GDI+ pads every measured string, so measure "cc" minus "c"
GlyphAdv(ch, px, style, fam) {
    key := ch "|" Round(px, 1) "|" style "|" fam
    if GlyphCache.Has(key)
        return GlyphCache[key]
    one := TextW(ch, px, style, fam)
    adv := TextW(ch ch, px, style, fam) - one
    GlyphCache[key] := [adv, (one - adv) / 2]
    return GlyphCache[key]
}

GTextTab(text, x, y, w, h, px, argb, style := 0, align := 0, valign := 1) {
    fam := UIFont()
    cell := GlyphAdv("0", px, style, fam)[1]
    tot := 0
    for ch in StrSplit(text)
        tot += IsDigit(ch) ? cell : GlyphAdv(ch, px, style, fam)[1]
    cx := (align = 0) ? x : (align = 1 ? x + (w - tot) / 2 : x + w - tot)
    for ch in StrSplit(text) {
        g := GlyphAdv(ch, px, style, fam)
        if (ch != " ") {
            ; digits are centred in their cell, other characters sit at their natural place
            ox := IsDigit(ch) ? (cell - g[1]) / 2 : 0
            GText(ch, cx + ox - g[2], y, g[1] + 12, h, px, argb, style, 0, valign, fam)
        }
        cx += IsDigit(ch) ? cell : g[1]
    }
}
; align: 0 left 1 center 2 right   valign: 0 top 1 middle 2 bottom   style: 0 regular 1 bold
GText(text, x, y, w, h, px, argb, style := 0, align := 0, valign := 1, fam := "", flags := 0) {
    if (fam = "")
        fam := UIFont()
    rc := Buffer(16)
    NumPut("Float", x, rc, 0)
    NumPut("Float", y, rc, 4)
    NumPut("Float", w, rc, 8)
    NumPut("Float", h, rc, 12)
    br := GBrush(argb)
    DllCall("gdiplus\GdipDrawString", "Ptr", HudG, "WStr", text, "Int", -1, "Ptr", GFont(fam, px, style), "Ptr", rc, "Ptr", GFmt(align, valign, flags), "Ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

TextW(text, px, style := 0, fam := "", flags := 0) {
    if (fam = "")
        fam := UIFont()
    rc := Buffer(16, 0)
    out := Buffer(16, 0)
    NumPut("Float", 4000, rc, 8)
    NumPut("Float", 100, rc, 12)
    cp := 0
    ln := 0
    DllCall("gdiplus\GdipMeasureString", "Ptr", HudG, "WStr", text, "Int", -1, "Ptr", GFont(fam, px, style), "Ptr", rc, "Ptr", GFmt(0, 1, flags), "Ptr", out, "Int*", &cp, "Int*", &ln)
    return NumGet(out, 8, "Float")
}

; ---- animation helpers ----
AlphaMul(c, k) => (Round(((c >> 24) & 0xFF) * k) << 24) | (c & 0xFFFFFF)

; An icon that changed (play -> pause, mute -> volume, other profile) zooms / fades into the new one.
DrawIconAnim(slot, name, cx, cy, size, col) {
    if !IconPrev.Has(slot)
        IconPrev[slot] := name
    if (IconPrev[slot] != name) {
        IconFrom[slot] := IconPrev[slot]
        IconT[slot] := A_TickCount
        IconPrev[slot] := name
        SetTimer(HudTick, 15)
    }
    t := IconT.Has(slot) ? (A_TickCount - IconT[slot]) / 220 : 1
    if (t >= 1) {
        DrawIcon(name, cx, cy, size, col)
        return
    }
    e := 1 - (1 - t) ** 2
    DrawIcon(IconFrom[slot], cx, cy, size * (1 - 0.35 * e), AlphaMul(col, 1 - e))
    DrawIcon(name, cx, cy, size * (0.65 + 0.35 * e), AlphaMul(col, e))
}

HudPulseFn() {                          ; slow redraw while a muted key is breathing
    if (!PulseNeed || HudAlpha <= 1) {
        SetTimer(HudPulseFn, 0)
        return
    }
    HudRender()
    HudPresent()
}

FlashAmt(btn) {
    if !FlashT.Has(btn)
        return 0.0
    t := (A_TickCount - FlashT[btn]) / 260
    if (t <= 0)
        return 1.0
    return (t >= 1) ? 0.0 : (1 - t) ** 2
}

CurrentVol() {
    if (HudFakeVol >= 0)
        return HudFakeVol
    try
        return Round(SoundGetVolume())
    catch
        return 0
}

CurrentMute() {
    if (HudFakeVol >= 0)
        return false
    try
        return SoundGetMute()
    catch
        return false
}

; ---- the HUD itself ----
HudRender() {
    Critical                            ; timers must not swap Media / state under a half-drawn frame
    global PulseNeed, ProfPrev, ProfFrom, ProfAnimT, HudHits, PosDisp, VolDisp
    hits := []                          ; clickable areas of this frame (window pixels)
    s := HudScale
    M := 16 * s
    perm := (Theme = "compact")         ; the compact theme is a pill all the time
    mm := perm ? 0.0 : Morph            ; 0 = full panel, 1 = pill (a spring: may overshoot a little)
    mc := Min(1.0, Max(0.0, mm))
    PulseNeed := false
    if (Profile != ProfPrev) {          ; profile switch: grow the name, slide the dots
        if (ProfPrev != "") {
            ProfFrom := ProfPrev
            ProfAnimT := A_TickCount
            SetTimer(HudTick, 15)
        }
        ProfPrev := Profile
    }
    pe := (A_TickCount - ProfAnimT < 450) ? 1 - (1 - (A_TickCount - ProfAnimT) / 450) ** 3 : 1.0
    pz := 1 + 0.28 * (1 - pe)           ; name size factor
    Wp := 380 * s                        ; pill
    Hp := 56 * s
    npl := NowPlaying()
    np := !perm && npl
    ext := np ? 50 * s : 0               ; extra row for title + progress
    Wf := perm ? Wp : 460 * s            ; full panel (the surface always has this size)
    Hf := perm ? Hp : 196 * s + ext
    PW := Wf + (Wp - Wf) * mm            ; the panel as drawn right now
    PH := Hf + (Hp - Hf) * mm
    HudEnsureSurface(Ceil(Wf + 2 * M), Ceil(Hf + 2 * M))
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", HudG, "UInt", HudBackdrop)

    accent := AccentOf(Profile)
    mode := CurrentMode(Profile)
    ; theme: "white" is the contrast colour (black on the light theme)
    light := (Theme = "light")
    white := light ? 0x000000 : 0xFFFFFF
    ink := light ? 0x1F2328 : 0xE6EDF3
    muted := light ? 0x57606A : 0x8B949E
    keyBg := light ? 0xFFFFFF : 0x1B2028
    panelC := light ? 0xF3F5F8 : (Theme = "glass" ? 0x0B0E13 : 0x11151B)
    panelA := (Theme = "glass") ? 0xB0 : 0xF2
    r0 := perm ? PH / 2 : 18 * s + (Hp / 2 - 18 * s) * mc

    ; the panel hugs the corner the HUD sits in (top-left once it was dragged), like an island growing from it
    HudLayout(&lx, &ly, &lsr, &lsb, &lcx, &lcy)
    ox := lsr ? M + Wf - PW : M
    oy := lsb ? M + Hf - PH : M
    tdx := ox - M
    tdy := oy - M

    ; shadow + panel + colour wash, from the cache (stretched while morphing between panel and pill)
    bg := (perm || mc >= 0.5) ? BgLayer("pill", Wp, Hp, accent) : BgLayer("full", Wf, Hf, accent)
    BgDraw(bg, ox - M, oy - M, PW + 2 * M, PH + 2 * M)
    drawFull := !perm && mc < 0.55
    if drawFull {
    W := Wf
    H := Hf
    HudFrame(ox, oy, PW, PH, tdx, tdy)
    ; header: accent dot with glow, profile name, mode chip, command chip
    dx := M + 28 * s
    dy := M + 36 * s
    FillCircle(Col(0x22, accent), dx, dy, 11 * s)
    FillCircle(Col(0x44, accent), dx, dy, 8.5 * s)
    FillCircle(Col(0xFF, accent), dx, dy, 5.5 * s)
    GText(Profile, M + 46 * s, M + 22 * s, 230 * s, 28 * s, 18 * s * pz, Col(0xFF, ink), 0, 0, 1, UIFont(true))

    chipRight := M + W - 22 * s
    if (mode != "" || Shifted) {
        txt := Shifted ? "SHIFT" : StrUpper(mode)
        cw := TextW(txt, 10.5 * s, 1) + 24 * s
        cx := chipRight - cw
        FillRound(Col(0x30, accent), cx, M + 25 * s, cw, 22 * s, 11 * s)
        StrokeRound(Col(0x90, accent), 1 * s, cx, M + 25 * s, cw, 22 * s, 11 * s)
        GText(txt, cx, M + 25 * s, cw, 22 * s, 10.5 * s, Col(0xFF, Lerp(accent, white, 0.4)), 1, 1, 1)
        chipRight := cx - 8 * s
    }
    cmd := ShownCommand()
    if (cmd != "") {
        cw := TextW(cmd, 12 * s, 0, "Consolas") + 22 * s
        cx := chipRight - cw
        FillRound(Col(0x16, white), cx, M + 25 * s, cw, 22 * s, 11 * s)
        GText(cmd, cx, M + 25 * s, cw, 22 * s, 12.5 * s, Col(0xFF, ink), 0, 1, 1, "Consolas")
    }

    ; body: three keycaps
    yb := M + 64 * s
    Loop 3 {
        btn := "K" A_Index
        kx := M + 22 * s + (A_Index - 1) * 88 * s
        hits.Push([kx, yb, kx + 78 * s, yb + 68 * s, btn])
        f := FlashAmt(btn)
        if (f > 0) {
            Loop 3
                FillRound(Col(Round(f * 22), accent), kx - A_Index * 2.5 * s, yb - A_Index * 2.5 * s, 78 * s + A_Index * 5 * s, 68 * s + A_Index * 5 * s, 12 * s + A_Index * 2.5 * s)
        }
        ic := IconFor(btn)
        ov := -1
        if (ic != "")
            ic := AdaptIcon(ic, &ov)
        bgc := Lerp(keyBg, accent, f * 0.9)
        if (ov >= 0 && (ic = "mute" || ic = "micoff")) {   ; muted: the key breathes red
            PulseNeed := true
            bgc := Lerp(bgc, ov, 0.10 + 0.12 * (0.5 + 0.5 * Sin(A_TickCount / 330)))
        }
        pd := PressD(btn)                ; spring: dips when pressed, rebounds a little
        kw := 78 * s * (1 - 0.07 * pd)
        kh := 68 * s * (1 - 0.07 * pd)
        kxs := kx + (78 * s - kw) / 2
        kys := yb + (68 * s - kh) / 2 + 1.5 * s * pd
        FillRound(Col(Round(0x34 * (1 - 0.5 * Max(0, pd))), 0), kxs, kys + (2.6 - 1.6 * Max(0, pd)) * s, kw, kh, 12 * s)   ; soft drop shadow
        FillRoundGrad(Col(0xFF, Lerp(bgc, white, light ? 0.0 : 0.07)), Col(0xFF, Lerp(bgc, 0x000000, light ? 0.07 : 0.22)), kxs, kys, kw, kh, 12 * s)
        StrokeRound(Col(0x30, Lerp(white, accent, f)), 1.1 * s, kxs, kys, kw, kh, 12 * s)
        HLine(Col(light ? 0x00 : 0x30, 0xFFFFFF), 1 * s, kxs + 12 * s, kxs + kw - 12 * s, kys + 1.2 * s)   ; light catching the top edge
        GText(A_Index, kx + 9 * s, yb + 5 * s, 16 * s, 14 * s, 10.5 * s, Col(0xB0, Lerp(muted, white, f)), 0, 0, 1)
        if (!Shifted && A_Index <= 3 && DoubleOf(btn) != "") {      ; this key also has a double-tap action
            FillRound(Col(0x2A, accent), kx + 51 * s, yb + 6 * s, 22 * s, 13 * s, 6.5 * s)
            GText("×2", kx + 51 * s, yb + 6 * s, 22 * s, 13 * s, 10.5 * s, Col(0xE0, Lerp(accent, white, 0.35)), 1, 1, 1)
        }
        keyInk := Col(0xFF, Lerp(ink, 0x0B0F14, f * 0.85))
        if (ic != "") {
            DrawIconAnim(btn, ic, kx + 39 * s, yb + 28 * s, 26 * s, (ov >= 0 && f < 0.3) ? Col(0xFF, ov) : keyInk)
            GText(LabelFor(btn), kx + 4 * s, yb + 44 * s, 70 * s, 20 * s, 11 * s, keyInk, 0, 1, 1)
        } else {
            GText(LabelFor(btn), kx + 4 * s, yb + 17 * s, 70 * s, 46 * s, 12.5 * s, keyInk, 0, 1, 1)
        }
    }

    ; knob: mode ring, body, pointer, press label, long-press progress
    kcx := M + 369 * s
    kcy := yb + 34 * s
    hits.Push([kcx - 40 * s, kcy - 40 * s, kcx + 40 * s, kcy + 40 * s, "C"])
    hasVol := HasVolume()
    vol := 0
    muted_ := false
    if hasVol {                         ; volume: 270 degree arc around the knob, gap at the bottom
        vol := CurrentVol()
        muted_ := CurrentMute()
        if (VolDisp < 0 || Abs(vol - VolDisp) < 0.5) {
            VolDisp := vol
        } else {                        ; the arc glides to the new level
            VolDisp += (vol - VolDisp) * 0.3
            SetTimer(HudTick, 15)
        }
        StrokeArc(Col(0x26, white), 3 * s, kcx, kcy, 46 * s, 135, 270)
        if (VolDisp > 0.2)
            StrokeArc(Col(0xFF, muted_ ? 0x57606A : accent), 3 * s, kcx, kcy, 46 * s, 135, 2.7 * VolDisp)
        ; ripples leave the knob when it is turned
        for dir in ["L", "R"] {
            if !FlashT.Has(dir)
                continue
            rt := (A_TickCount - FlashT[dir]) / 650
            if (rt >= 0 && rt < 1)
                StrokeCircle(Col(Round(0x60 * (1 - rt) ** 2), accent), 2 * s, kcx, kcy, (30 + 20 * rt) * s)
        }
    }
    modes := ModeList(Profile)
    if (modes.Length = 0) {
        StrokeCircle(Col(0x26, white), 2 * s, kcx, kcy, 37 * s)
    } else {
        n := modes.Length
        cur := ModeIdx.Has(Profile) ? ModeIdx[Profile] : 1
        gap := (n = 1) ? 0 : 16
        Loop n {
            seg := 360 / n - gap
            st := -90 + (A_Index - 1) * 360 / n + gap / 2
            on := (A_Index = cur)
            StrokeArc(on ? Col(0xFF, accent) : Col(0x2E, white), (on ? 3.6 : 2.4) * s, kcx, kcy, 37 * s, st, seg)
        }
    }
    fc := FlashAmt("C")
    if (fc > 0)
        FillCircle(Col(Round(fc * 40), accent), kcx, kcy, 33 * s)
    FillCircle(Col(0xFF, Lerp(keyBg, accent, fc * 0.9)), kcx, kcy, 27 * s)
    StrokeCircle(Col(0x34, Lerp(white, accent, fc)), 1.2 * s, kcx, kcy, 27 * s)
    rad := (-90 + KnobAng) * 0.0174533
    FillCircle(Col(0xFF, Lerp(accent, white, 0.25)), kcx + 20 * s * Cos(rad), kcy + 20 * s * Sin(rad), 3 * s)
    knobInk := Col(0xFF, Lerp(ink, 0x0B0F14, fc * 0.85))
    kic := IconFor("C")
    vt := A_TickCount - VolShowT
    if (hasVol && vt < 1300) {          ; right after a turn: the level as a big number instead of the icon
        va := (vt < 1000) ? 255 : Round(255 * (1 - (vt - 1000) / 300))
        GTextTab(muted_ ? "×" : vol, kcx - 26 * s, kcy - 14 * s, 52 * s, 28 * s, 21 * s, Col(va, ink), 1, 1, 1)
        SetTimer(HudTick, 15)
    } else if (kic != "") {
        kov := -1
        kic := AdaptIcon(kic, &kov)
        DrawIconAnim("C", kic, kcx, kcy, 20 * s, (kov >= 0 && fc < 0.3) ? Col(0xFF, kov) : knobInk)
    }
    else
        GText(LabelFor("C"), kcx - 21 * s, kcy - 9 * s, 42 * s, 18 * s, 10.5 * s, knobInk, 0, 1, 1)
    if (LongProg > 0)
        StrokeArc(Col(0xFF, white), 3.2 * s, kcx, kcy, 43 * s, -90, LongProg * 360)

    ; row under the pad: volume bar (or a hint) on the left, knob direction labels on the right
    rowY := yb + 78 * s
    if hasVol {
        GText(muted_ ? Tr("MUTED", "WYCISZONE") : Format(Tr("Volume {1}%", "Głośność {1}%"), vol), M + 22 * s, rowY, 200 * s, 16 * s, 10.5 * s, Col(0xFF, muted_ ? muted : ink), 1, 0, 1)
    } else {
        GText(Shifted ? Tr("release = next profile · or press a key", "puść = następny profil · lub klawisz") : Tr("hold the knob: layer / next profile", "przytrzymaj: warstwa / nast. profil"), M + 22 * s, rowY, 250 * s, 16 * s, 10.5 * s, Col(0xB0, muted), 0, 0, 1)
    }
    hits.Push([M + 282 * s, rowY - 3 * s, M + 362 * s, rowY + 19 * s, "L"])
    hits.Push([M + 376 * s, rowY - 3 * s, M + 456 * s, rowY + 19 * s, "R"])
    fl := FlashAmt("L")
    fr := FlashAmt("R")
    GText("‹ " LabelFor("L"), M + 282 * s, rowY, 80 * s, 16 * s, 10.5 * s, Col(0xFF, Lerp(muted, accent, fl)), 0, 2, 1)
    GText(LabelFor("R") " ›", M + 376 * s, rowY, 80 * s, 16 * s, 10.5 * s, Col(0xFF, Lerp(muted, accent, fr)), 0, 0, 1)

    ; now playing: title, artist and a progress bar (Media profile, only while something is loaded)
    if np {
        ty := M + 164 * s
        tx := M + 22 * s
        if ArtBmp {                     ; album cover on the left
            DrawArt(tx, ty - 1 * s, 44 * s, 8 * s)
            tx += 54 * s
        }
        room := W - 22 * s - tx
        tt := FitText(Media["title"], 12.5 * s, room, 1)
        GText(tt, tx, ty, room, 18 * s, 12.5 * s, Col(0xFF, ink), 1, 0, 1)
        tw := TextW(tt, 12.5 * s, 1)
        who := Media.Has("artist") ? Media["artist"] : ""
        if (who != "" && room - tw > 70 * s)
            GText(FitText(who, 12.5 * s, room - tw - 10 * s), tx + tw + 10 * s, ty, room - tw - 10 * s, 18 * s, 12.5 * s, Col(0xFF, muted), 0, 0, 1)
        dur := Media.Has("dur") ? Number(Media["dur"]) : 0
        if (dur > 0) {
            pos := MediaPos()
            if (PosDisp < 0 || Abs(pos - PosDisp) < 1.6) {
                PosDisp := pos
            } else {                    ; a seek: glide to the new spot
                PosDisp += (pos - PosDisp) * 0.25
                SetTimer(HudTick, 15)
            }
            by := ty + 25 * s
            bx := tx
            FillRound(Col(0x26, white), bx, by, room, 5 * s, 2.5 * s)
            FillRound(Col(Media["state"] = "Playing" ? 0xFF : 0x90, accent), bx, by, Max(5 * s, room * PosDisp / dur), 5 * s, 2.5 * s)
            GTextTab(FmtTime(pos), bx, by + 8 * s, 70 * s, 14 * s, 10.5 * s, Col(0xD0, muted), 0, 0, 1)
            GTextTab(FmtTime(dur), bx + room - 70 * s, by + 8 * s, 70 * s, 14 * s, 10.5 * s, Col(0xD0, muted), 0, 2, 1)
        }
    }

    ; profile dots, the active one stretches into a pill
    n := ProfileOrder.Length
    dd := 7 * s
    gp := 8 * s
    aw := 24 * s
    total := (n - 1) * dd + aw + (n - 1) * gp
    px := M + W / 2 - total / 2
    py := M + 172 * s + ext
    for i, nm in ProfileOrder {
        ac := AccentOf(nm)
        wg := (nm = Profile) ? pe : ((nm = ProfFrom && pe < 1) ? 1 - pe : 0)
        wd := dd + (aw - dd) * wg
        FillRound(Col(Round(0x70 + 0x8F * wg), ac), px, py - dd / 2, wd, dd, dd / 2)
        hits.Push([px - 3 * s, py - 10 * s, px + wd + 3 * s, py + 10 * s, "P:" nm])
        px += wd + gp
    }

    ; connection status of the pad, bottom left
    sc := (PadPresent = 1) ? 0x3FB950 : (PadPresent = 0 ? 0xF85149 : muted)
    FillCircle(Col(0xFF, sc), M + 24 * s, py, 3.5 * s)
    GText(PadPresent = 1 ? "Pad" : (PadPresent = 0 ? Tr("Pad not found", "Brak pada") : "Pad ?"), M + 32 * s, py - 8 * s, 120 * s, 16 * s, 10.5 * s, Col(0xD0, PadPresent = 0 ? sc : muted), 0, 0, 1)
    HudFrameEnd()
    et := A_TickCount - ExpandT
    if (!perm && et < 560) {            ; content arrives in three beats after the panel has grown
        for band in [[0, 56 * s, 0], [56 * s, 94 * s, 90], [150 * s, Hf - 150 * s, 180]] {
            ea := Min(1.0, Max(0.0, (et - band[3] - 60) / 200))
            if (ea < 1) {               ; cover the band with plain backdrop, fading away
                bx := M + 6 * s + tdx
                byy := M + band[1] + tdy
                DllCall("gdiplus\GdipSetClipRect", "Ptr", HudG, "Float", bx, "Float", byy, "Float", W - 12 * s, "Float", band[2], "Int", 0)
                BgDraw(BgLayer("full", Wf, Hf, accent), ox - M, oy - M, PW + 2 * M, PH + 2 * M, 1 - ea)
                DllCall("gdiplus\GdipResetClip", "Ptr", HudG)
            }
        }
    }
    if (mc >= 0.5) {
        hits := []
    } else {
        for hh in hits {                ; the layout above was drawn in the panel's own frame
            hh[1] += tdx
            hh[3] += tdx
            hh[2] += tdy
            hh[4] += tdy
        }
    }
    if (mc > 0)                         ; fade the full layout out while the panel shrinks
        FillRound(Col(Round(255 * Min(1.0, mc / 0.5)), panelC), ox, oy, PW, PH, r0)
    }

    drawPill := perm || mc > 0.4
    if drawPill {
        ; the pill is a mini pad: profile + what is happening, the three keys, the knob (volume ring / mode ring)
        W := Wp
        H := Hp
        HudFrame(ox, oy, PW, PH, tdx, tdy)
        phits := []
        cy := M + H / 2
        recent := (A_TickCount - LastTick < 1300 && LastLabel != "")
        tx0 := M + 40 * s                   ; text column: a little further right when the cover is shown
        if (ArtBmp && npl && AlbumArt) {
            DrawArt(M + 11 * s, cy - 14 * s, 28 * s, 7 * s)
            tx0 := M + 48 * s
        } else {
            FillCircle(Col(0x22, accent), M + 24 * s, cy, 9 * s)
            FillCircle(Col(0xFF, accent), M + 24 * s, cy, 5 * s)
        }
        GText(Profile, tx0, M + 7 * s, 140 * s, 22 * s, 14.5 * s * pz, Col(0xFF, ink), 0, 0, 1, UIFont(true))
        sub := ""
        subCol := Lerp(muted, ink, 0.55)         ; readable on the tinted backdrop
        if Shifted {
            sub := "SHIFT layer"
            subCol := Lerp(accent, white, 0.4)
        } else if recent {
            sub := LastLabel
            subCol := Lerp(accent, white, 0.4)
        } else if npl {
            sub := Media["title"] ((Media.Has("artist") && Media["artist"] != "") ? " · " Media["artist"] : "")
        } else if (mode != "") {
            sub := StrUpper(mode)
        }
        if (sub != "")
            GText(FitText(sub, 10.5 * s, 134 * s - (tx0 - M - 40 * s)), tx0, M + 29 * s, 140 * s, 16 * s, 10.5 * s, Col(0xFF, subCol), 0, 0, 1)
        ; three keys
        Loop 3 {
            btn := "K" A_Index
            kxc := M + (206 + (A_Index - 1) * 32) * s
            f := FlashAmt(btn)
            ic := IconFor(btn)
            ov := -1
            if (ic != "")
                ic := AdaptIcon(ic, &ov)
            bgc := Lerp(keyBg, accent, f * 0.9)
            if (ov >= 0 && (ic = "mute" || ic = "micoff")) {
                PulseNeed := true
                bgc := Lerp(bgc, ov, 0.10 + 0.12 * (0.5 + 0.5 * Sin(A_TickCount / 330)))
            }
            FillRound(Col(0xFF, bgc), kxc - 14 * s, cy - 14 * s, 28 * s, 28 * s, 9 * s)
            StrokeRound(Col(0x30, Lerp(white, accent, f)), 1 * s, kxc - 14 * s, cy - 14 * s, 28 * s, 28 * s, 9 * s)
            ink2 := Col(0xFF, Lerp(ink, 0x0B0F14, f * 0.85))
            if (ic != "")
                DrawIconAnim("p" btn, ic, kxc, cy, 15 * s, (ov >= 0 && f < 0.3) ? Col(0xFF, ov) : ink2)
            else
                GText(SubStr(LabelFor(btn), 1, 3), kxc - 14 * s, cy - 14 * s, 28 * s, 28 * s, 9 * s, ink2, 0, 1, 1)
            phits.Push([kxc - 15 * s, cy - 18 * s, kxc + 15 * s, cy + 18 * s, btn])
        }
        ; knob: volume arc when the profile has volume, otherwise the mode ring
        kx2 := M + 310 * s
        hv := HasVolume()
        if hv {
            vv := CurrentVol()
            mu := CurrentMute()
            StrokeArc(Col(0x26, white), 2.6 * s, kx2, cy, 17 * s, 135, 270)
            if (vv > 0)
                StrokeArc(Col(0xFF, mu ? 0x57606A : accent), 2.6 * s, kx2, cy, 17 * s, 135, 2.7 * vv)
        } else {
            md := ModeList(Profile)
            if (md.Length = 0) {
                StrokeCircle(Col(0x26, white), 2 * s, kx2, cy, 17 * s)
            } else {
                n2 := md.Length
                cur2 := ModeIdx.Has(Profile) ? ModeIdx[Profile] : 1
                Loop n2 {
                    gp2 := (n2 = 1) ? 0 : 20
                    StrokeArc(A_Index = cur2 ? Col(0xFF, accent) : Col(0x2E, white), (A_Index = cur2 ? 3 : 2.2) * s, kx2, cy, 17 * s, -90 + (A_Index - 1) * 360 / n2 + gp2 / 2, 360 / n2 - gp2)
                }
            }
        }
        fc2 := FlashAmt("C")
        FillCircle(Col(0xFF, Lerp(keyBg, accent, fc2 * 0.9)), kx2, cy, 12 * s)
        StrokeCircle(Col(0x34, Lerp(white, accent, fc2)), 1 * s, kx2, cy, 12 * s)
        kic := IconFor("C")
        if (kic != "") {
            kov := -1
            kic := AdaptIcon(kic, &kov)
            DrawIconAnim("pC", kic, kx2, cy, 11 * s, (kov >= 0 && fc2 < 0.3) ? Col(0xFF, kov) : Col(0xFF, Lerp(ink, 0x0B0F14, fc2 * 0.85)))
        }
        phits.Push([kx2 - 20 * s, cy - 22 * s, kx2 + 20 * s, cy + 22 * s, "C"])
        FillCircle(Col(0xFF, (PadPresent = 1) ? 0x3FB950 : (PadPresent = 0 ? 0xF85149 : muted)), M + W - 13 * s, cy, 3.2 * s)
        if npl {                        ; track progress as a hairline along the bottom
            pdur := Media.Has("dur") ? Number(Media["dur"]) : 0
            if (pdur > 0) {
                FillRound(Col(0x22, white), M + 26 * s, M + H - 7 * s, W - 52 * s, 2.5 * s, 1.2 * s)
                FillRound(Col(Media["state"] = "Playing" ? 0xFF : 0x90, accent), M + 26 * s, M + H - 7 * s, Max(2.5 * s, (W - 52 * s) * MediaPos() / pdur), 2.5 * s, 1.2 * s)
            }
        }
        HudFrameEnd()
        if (perm || mc >= 0.5) {
            for hh in phits {
                hh[1] += tdx
                hh[3] += tdx
                hh[2] += tdy
                hh[4] += tdy
                hits.Push(hh)
            }
            hits.Push([ox, oy, ox + PW, oy + PH, "EXPAND"])
        }
        if (!perm && mc < 0.85)         ; and fade the pill in
            FillRound(Col(Round(255 * Min(1.0, Max(0.0, 1 - (mc - 0.45) / 0.4))), panelC), ox, oy, PW, PH, r0)
    }

    StrokeRound(Col(Theme = "glass" ? 0x55 : 0x2A, white), 1.2 * s, ox + 0.6 * s, oy + 0.6 * s, PW - 1.2 * s, PH - 1.2 * s, r0)
    HudHits := hits
    if PulseNeed
        SetTimer(HudPulseFn, 70)
}

; clip drawing to the panel and move the origin to its top-left, so the layouts keep their own coordinates
HudFrame(x, y, w, h, tx, ty) {
    DllCall("gdiplus\GdipSetClipRect", "Ptr", HudG, "Float", x, "Float", y, "Float", w, "Float", h, "Int", 0)
    DllCall("gdiplus\GdipTranslateWorldTransform", "Ptr", HudG, "Float", tx, "Float", ty, "Int", 0)
}

HudFrameEnd() {
    DllCall("gdiplus\GdipResetWorldTransform", "Ptr", HudG)
    DllCall("gdiplus\GdipResetClip", "Ptr", HudG)
}

; Where the HUD window goes. (ex, ey) = expanded position, always fully on screen; sr / sb = which side of the
; screen the panel leans to (the island grows from there); (cx, cy) = window position at which the collapsed
; pill sits on the nearest screen edge.
HudLayout(&ex, &ey, &sr, &sb, &cx, &cy) {
    s := HudScale
    M := 16 * s
    got := false
    if (HudX != "") {
        mx := HudX + HudSW / 2
        my := HudY + HudSH / 2
        Loop MonitorGetCount() {
            MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
            if (mx >= l && mx < r && my >= t && my < b) {
                got := true
                break
            }
        }
        if !got
            ActiveMonitorArea(&l, &t, &r, &b)
        ex := HudX
        ey := HudY
    } else {
        ActiveMonitorArea(&l, &t, &r, &b)
        pos := StrLower(Setting("OverlayPos", "bottom-right"))
        ex := InStr(pos, "left") ? l + Round(8 * s) : r - HudSW - Round(8 * s)
        ey := InStr(pos, "top") ? t + Round(8 * s) : b - HudSH - Round(8 * s)
    }
    ex := Min(Max(ex, l + 4 * s - M), r - HudSW - 4 * s + M)     ; the whole panel stays visible
    ey := Min(Max(ey, t + 4 * s - M), b - HudSH - 4 * s + M)
    sr := (ex + HudSW / 2 > (l + r) / 2)
    sb := (ey + HudSH / 2 > (t + b) / 2)
    ; the pill: flush with the nearest edge (left / right, or top / bottom when that one is closer)
    Wp := 380 * s
    Hp := 56 * s
    oxp := sr ? HudSW - M - Wp : M                                ; pill position inside the surface
    oyp := sb ? HudSH - M - Hp : M
    pcx := ex + HudSW / 2
    pcy := ey + HudSH / 2
    dH := Min(pcx - l, r - pcx)
    dV := Min(pcy - t, b - pcy)
    gap := 8 * s
    if (dH <= dV) {
        px := sr ? r - gap - Wp : l + gap
        py := ey + oyp
    } else {
        px := ex + oxp
        py := sb ? b - gap - Hp : t + gap
    }
    cx := px - oxp
    cy := py - oyp
}

HudPresent() {
    if !HudHwnd
        return
    HudLayout(&ex, &ey, &sr, &sb, &cx, &cy)
    k := (Theme = "compact") ? 0.0 : Min(1.0, Max(0.0, Morph))
    x := Round(ex + (cx - ex) * k)       ; the window travels to the edge while the panel shrinks
    y := Round(ey + (cy - ey) * k)
    pt := Buffer(8)
    sz := Buffer(8)
    src := Buffer(8, 0)
    bf := Buffer(4, 0)
    NumPut("Int", x, pt, 0)
    NumPut("Int", y, pt, 4)
    NumPut("Int", HudSW, sz, 0)
    NumPut("Int", HudSH, sz, 4)
    NumPut("UChar", Round(HudAlpha), bf, 2)
    NumPut("UChar", 1, bf, 3)
    DllCall("UpdateLayeredWindow", "Ptr", HudHwnd, "Ptr", 0, "Ptr", HudDragging ? 0 : pt, "Ptr", sz, "Ptr", HudHdc, "Ptr", src, "UInt", 0, "Ptr", bf, "UInt", 2)
}

HudSavePng(path) {
    bmp := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", HudSW, "Int", HudSH, "Int", HudSW * 4, "Int", 0xE200B, "Ptr", HudBits, "Ptr*", &bmp)
    clsid := Buffer(16)
    DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", clsid)
    r := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", bmp, "WStr", path, "Ptr", clsid, "Ptr", 0)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    return r
}

; ---- first-run welcome (also in the tray: "How it works") ----
ShowWelcome(*) {
    global WG, WGpic, WGtitle, WGtext, WGcount, WGnext, WGback, WGstep
    if IsObject(WG) {
        WG.Show()
        return
    }
    WGstep := 1
    WG := Gui("+AlwaysOnTop", Tr("MacroPad profiles", "Profile MacroPad"))
    WG.BackColor := "11151B"
    WG.MarginX := 28
    WG.MarginY := 22
    WG.SetFont("s9 c8B949E", UIFont())
    WGcount := WG.Add("Text", "w480", "")
    WGpic := WG.Add("Picture", "xm w480 h273", "")
    WG.SetFont("s15 cFFFFFF", UIFont(true))
    WGtitle := WG.Add("Text", "xm w480 y+14", "")
    WG.SetFont("s10 cB8C0CC", UIFont())
    WGtext := WG.Add("Text", "xm w480 h66 y+4", "")
    WGback := WG.Add("Button", "xm w100 y+16", Tr("Back", "Wstecz"))
    WGnext := WG.Add("Button", "x+10 w120 Default", Tr("Next", "Dalej"))
    WGback.OnEvent("Click", WelcomeGo.Bind(-1))
    WGnext.OnEvent("Click", WelcomeGo.Bind(1))
    WG.OnEvent("Close", WelcomeClose)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", WG.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
    for c in [WGback, WGnext]
        try DllCall("uxtheme\SetWindowTheme", "Ptr", c.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
    WelcomeShow()
    WG.Show()
}

WelcomeSteps() => [
    [Tr("The three keys", "Trzy klawisze"), Tr("K1, K2 and K3 do whatever the active profile says. The label shows what, and the icon follows the state: play / pause, muted, volume.", "K1, K2 i K3 robią to, co ustala aktywny profil. Podpis mówi co, a ikona pokazuje stan: odtwarzanie, wyciszenie, głośność."), ["K1", "K2", "K3"]],
    [Tr("Turn the knob", "Obróć pokrętło"), Tr("Left and right are the second pair of actions: volume, zoom, scroll. In the Media profile the ring around the knob is the volume.", "Obrót w lewo i w prawo to druga para akcji: głośność, powiększenie, przewijanie. W profilu Media pierścień wokół pokrętła pokazuje głośność."), ["L", "R", "C"]],
    [Tr("Press the knob", "Naciśnij pokrętło"), Tr("A short press runs the knob's own action, for example mute. Profiles with modes use it to change the mode.", "Krótkie naciśnięcie uruchamia akcję pokrętła, na przykład wyciszenie. W profilach z trybami zmienia tryb."), ["C"]],
    [Tr("Hold the knob", "Przytrzymaj pokrętło"), Tr("Hold it for a moment: a ring fills and the Shift layer opens. Press a key meanwhile for a second action. Let go without pressing anything and the next profile is selected.", "Przytrzymaj chwilę: pierścień się wypełni i otworzy się warstwa Shift. Klawisz naciśnięty w tym czasie robi drugą akcję. Samo puszczenie wybiera następny profil."), ["C"]],
    [Tr("Click, drag, dock", "Klikaj, przeciągaj, odkładaj"), Tr("Everything on the HUD is clickable, dots included. Drag it by an empty spot, right click puts it back. When idle it shrinks into a pill at the screen edge.", "Na panelu wszystko da się kliknąć, kropki też. Przeciągnij go za puste miejsce, a prawy przycisk odłoży go z powrotem. Nieużywany zwija się przy krawędzi ekranu."), ["DOTS"]]
]

WelcomeGo(delta, *) {
    global WGstep
    WGstep += delta
    if (WGstep > WelcomeSteps().Length) {
        WelcomeClose()
        return
    }
    WGstep := Max(1, WGstep)
    WelcomeShow()
}

WelcomeShow() {
    st := WelcomeSteps()[WGstep]
    WGcount.Value := Format(Tr("STEP {1} OF {2}", "KROK {1} Z {2}"), WGstep, WelcomeSteps().Length)
    WGtitle.Value := st[1]
    WGtext.Value := st[2]
    WGback.Enabled := (WGstep > 1)
    WGnext.Text := (WGstep = WelcomeSteps().Length) ? Tr("Got it", "Gotowe") : Tr("Next", "Dalej")
    f := WelcomeImage(st[3])
    if (f != "")
        WGpic.Value := "*w" Round(480 * A_ScreenDPI / 96) " *h-1 " f
}

; the HUD, rendered with neutral demo values, with the parts that the step talks about lit up
WelcomeImage(ids) {
    global Profile, Media, HudFakeVol, Morph, Collapsed, HudBackdrop, ExpandT, VolDisp, WelcomeFile
    old := [Profile, Media, HudFakeVol, Morph, Collapsed, HudBackdrop, ExpandT, VolDisp]
    Profile := Cfg.Has("Media") ? "Media" : ProfileOrder[1]
    Media := Map()
    HudFakeVol := 42
    Morph := 0.0
    Collapsed := false
    ExpandT := 0
    VolDisp := -1.0
    HudBackdrop := Col(0xFF, 0x11151B)
    f := A_Temp "\macropad-welcome-" ids.Length "-" ids[1] ".png"
    try {
        HudRender()
        accent := AccentOf(Profile)
        for h in HudHits {
            hit := false
            for id in ids {
                if (h[5] = id || (id = "DOTS" && SubStr(h[5], 1, 2) = "P:"))
                    hit := true
            }
            if hit {
                g := 4 * HudScale
                FillRound(Col(0x26, accent), h[1] - g, h[2] - g, h[3] - h[1] + 2 * g, h[4] - h[2] + 2 * g, 14 * HudScale)
                StrokeRound(Col(0xFF, Lerp(accent, 0xFFFFFF, 0.25)), 2.4 * HudScale, h[1] - g, h[2] - g, h[3] - h[1] + 2 * g, h[4] - h[2] + 2 * g, 14 * HudScale)
            }
        }
        HudSavePng(f)
    }
    Profile := old[1]
    Media := old[2]
    HudFakeVol := old[3]
    Morph := old[4]
    Collapsed := old[5]
    HudBackdrop := old[6]
    ExpandT := old[7]
    VolDisp := old[8]
    HudRender()
    return FileExist(f) ? f : ""
}

WelcomeClose(*) {
    global WG
    try FileAppend(A_Now, WelcomeMark)
    WG.Destroy()
    WG := ""
}
; ---- drag the HUD with the left button; right click puts it back in its corner ----
HudHitAt(x, y) {
    for h in HudHits
        if (x >= h[1] && x < h[3] && y >= h[2] && y < h[4])
            return h[5]
    return ""
}

HudClick(hit) {
    if (hit = "EXPAND")
        HudShow()
    else if (SubStr(hit, 1, 2) = "P:")
        SetProfile(SubStr(hit, 3))
    else
        Press(hit)                      ; K1-K3, L, R, C: same as the physical control
}

HudMouse(wParam, lParam, msg, hwnd) {
    global HudDragging, HudX, HudY
    if (hwnd != HudHwnd)
        return
    if (msg = 0x201) {
        hit := HudHitAt(lParam & 0xFFFF, (lParam >> 16) & 0xFFFF)
        if (hit != "") {                ; a click on a key / knob / dot / pill
            KeyWait("LButton")
            WinGetPos(&wx, &wy, , , "ahk_id " hwnd)
            MouseGetPos(&mx, &my)
            if (HudHitAt(mx - wx, my - wy) = hit)
                HudClick(hit)
            return 0
        }
        HudDragging := true
        HudShow()
        PostMessage(0xA1, 2, 0, , "ahk_id " hwnd)      ; WM_NCLBUTTONDOWN on HTCAPTION: the system move loop
        return 0
    }
    if (msg = 0x232) {
        HudDragging := false
        WinGetPos(&x, &y, , , "ahk_id " hwnd)
        HudX := x
        HudY := y
        SaveState()
        HudShow()
        return
    }
    if (msg = 0x205) {
        HudX := ""
        HudY := ""
        SaveState()
        HudPresent()
        return 0
    }
}

HudResetPos() {
    global HudX, HudY
    HudX := ""
    HudY := ""
    SaveState()
    HudShow()
}

; ---- HUD behaviour: show, fade, idle, flash ----
HudShow() {
    global HudTarget
    if (HudMode = "off")
        return
    if (!HudFullscreen && IsFullscreen())
        return
    global LastShow, Collapsed, ExpandT
    LastShow := A_TickCount
    if Collapsed
        ExpandT := A_TickCount
    Collapsed := false
    SetTimer(HudHideFn, 0)
    SampleAudio()                  ; fresh audio state for the play / pause icon
    HudTarget := 255
    SetTimer(HudIdleFn, -HudAutoHideMs)
    SetTimer(HudTick, 15)
    SetTimer(HudPoll, 80)
}

HudIdleFn() {
    global HudTarget
    if (Shifted || HudDragging) {      ; keep it visible while the knob is held or the HUD is dragged
        SetTimer(HudIdleFn, -HudAutoHideMs)
        return
    }
    global Collapsed
    Collapsed := HudCollapse            ; idle: the panel shrinks into the pill first
    if (HudMode = "pinned") {
        HudTarget := HudIdle
    } else if HudCollapse {
        SetTimer(HudHideFn, -750)       ; auto mode: the pill disappears once the shrink has settled
    } else {
        HudTarget := 0
    }
    SetTimer(HudTick, 15)
}

HudHideFn() {
    global HudTarget
    if (Collapsed && !Shifted && !HudDragging && HudMode != "pinned") {
        HudTarget := 0
        SetTimer(HudTick, 15)
    }
}

HudApplyMode() {
    global HudTarget
    if (HudMode = "off") {
        HudTarget := 0
        SetTimer(HudTick, 15)
    } else {
        HudShow()
    }
}

HudFlash(btn) {
    global KnobTarget, LastLabel, LastTick, VolShowT
    if (HudMode = "off")
        return
    FlashT[btn] := A_TickCount
    if ((btn = "L" || btn = "R") && HasVolume())
        VolShowT := A_TickCount
    LastLabel := (btn = "L" ? "‹ " : "") LabelFor(btn) (btn = "R" ? " ›" : "")
    LastTick := A_TickCount
    if (btn = "L")
        KnobTarget -= 30
    else if (btn = "R")
        KnobTarget += 30
    HudShow()
}

HudProgress(p) {
    global LongProg
    LongProg := p
    if (HudMode != "off")
        SetTimer(HudTick, 15)
}

HudTick() {
    global HudAlpha, KnobAng, Morph, MorphV
    busy := false
    ; Dynamic-Island style: the panel springs between full size and pill (slight overshoot)
    tgt := Collapsed ? 1.0 : 0.0
    dm := tgt - Morph
    if (Abs(dm) > 0.002 || Abs(MorphV) > 0.002) {
        MorphV := MorphV * 0.62 + dm * 0.14
        Morph += MorphV
        busy := true
    } else {
        Morph := tgt
        MorphV := 0.0
    }
    d := HudTarget - HudAlpha
    if (Abs(d) > 1) {
        HudAlpha += d * 0.28
        busy := true
    } else {
        HudAlpha := HudTarget
    }
    dk := KnobTarget - KnobAng
    if (Abs(dk) > 0.5) {
        KnobAng += dk * 0.35
        busy := true
    } else {
        KnobAng := KnobTarget
    }
    for k, t in FlashT
        if (A_TickCount - t < 660)
            busy := true
    for k, t in IconT
        if (A_TickCount - t < 240)
            busy := true
    if (A_TickCount - ProfAnimT < 470 || A_TickCount - ExpandT < 560)
        busy := true
    if (LongProg > 0 || A_TickCount - LastTick < 1300)
        busy := true
    HudRender()
    HudPresent()
    if !busy
        SetTimer(HudTick, 0)
}

; the volume changes outside our control (keys, other apps): keep the bar honest while visible
HudPoll() {
    global HudLastVol
    if (HudAlpha <= 1) {
        SetTimer(HudPoll, 0)
        return
    }
    ; fast right after an interaction, lazy while the HUD just sits there (pinned)
    SetTimer(HudPoll, (A_TickCount - LastShow < 4000) ? 80 : 700)
    ; only read what the visible icons and the volume bar actually show
    used := ""
    for b in ["K1", "K2", "K3", "C"]
        used .= IconFor(b) " "
    now := PadPresent
    if InStr(used, "playpause") {
        SampleAudio()
        now .= "|" IsPlaying()
    }
    if (InStr(used, "mute") || HasVolume())
        now .= "|" CurrentVol() "|" CurrentMute()
    if InStr(used, "mic")
        now .= "|" MicMuted()
    if HasVolume() {
        MediaEnsure()
        MediaRead()
        if NowPlaying()
            now .= "|" Media["title"] "|" Media["state"] "|" Integer(MediaPos())
    }
    if (now != HudLastVol) {
        HudLastVol := now
        HudRender()
        HudPresent()
    }
}

SetHudMode(m) {
    global HudMode
    HudMode := m
    SaveState()
    HudApplyMode()
    UpdateTray()
}

; ---------------- TRAY ----------------
ToggleAuto(*) {
    global AutoSwitch
    AutoSwitch := !AutoSwitch
    SaveState()
    UpdateTray()
}

ToggleDebug(*) {
    global Debug
    Debug := !Debug
    UpdateTray()
}

SetCheck(menuObj, item, on) {
    if on
        menuObj.Check(item)
    else
        menuObj.Uncheck(item)
}

UpdateTray() {
    if !IsObject(HudMenu)          ; tray not built yet
        return
    for n in ProfileOrder
        A_TrayMenu.Uncheck(n)
    A_TrayMenu.Check(Profile)
    SetCheck(A_TrayMenu, Tr("Auto-switch by app", "Zmieniaj profil razem z programem"), AutoSwitch)
    SetCheck(A_TrayMenu, Tr("Start with Windows", "Uruchamiaj z Windows"), IsAutostart())
    SetCheck(ToolsMenu, Tr("Button preview (debug)", "Podgląd przycisków (diagnostyka)"), Debug)
    SetCheck(HudMenu, Tr("Auto-hide", "Znika sam"), HudMode = "auto")
    SetCheck(HudMenu, Tr("Always visible", "Zawsze widoczny"), HudMode = "pinned")
    SetCheck(HudMenu, Tr("Off", "Wyłączony"), HudMode = "off")
    for t in ["dark", "light", "glass", "compact"]
        SetCheck(ThemeMenu, NameOf(t), Theme = t)
    for a in ["profile", "app", "wallpaper"]
        SetCheck(AccentMenu, NameOf(a), AccentSource = a)
    for sz in [70, 85, 100]
        SetCheck(SizeMenu, sz "%", HudSize = sz)
    A_IconTip := "MacroPad: " Profile (PadPresent = 0 ? Tr(" (pad not found)", " (brak pada)") : "")
    TrayIcon()
}

BuildTray() {
    global HudMenu, ThemeMenu, AccentMenu, SizeMenu, ToolsMenu
    A_TrayMenu.Delete()
    for n in ProfileOrder
        A_TrayMenu.Add(n, ((name, *) => SetProfile(name)).Bind(n))
    A_TrayMenu.Add()
    A_TrayMenu.Add(Tr("Auto-switch by app", "Zmieniaj profil razem z programem"), ToggleAuto)
    A_TrayMenu.Add(Tr("Start with Windows", "Uruchamiaj z Windows"), ToggleAutostart)
    A_TrayMenu.Add(Tr("Settings…", "Ustawienia…"), ShowSettings)
    A_TrayMenu.Add()
    LangMenu := Menu()
    for l, label in Map("auto", Tr("Same as Windows", "Jak w Windows"), "en", "English", "pl", "Polski") {
        LangMenu.Add(label, ((code, *) => SetLanguage(code)).Bind(l))
        SetCheck(LangMenu, label, l = StrLower(Setting("Language", "auto")))
    }
    ; Look: everything about how the HUD appears
    LookMenu := Menu()
    HudMenu := Menu()
    HudMenu.Add(Tr("Auto-hide", "Znika sam"), (*) => SetHudMode("auto"))
    HudMenu.Add(Tr("Always visible", "Zawsze widoczny"), (*) => SetHudMode("pinned"))
    HudMenu.Add(Tr("Off", "Wyłączony"), (*) => SetHudMode("off"))
    LookMenu.Add(Tr("Visibility", "Widoczność"), HudMenu)
    ThemeMenu := Menu()
    for t in ["dark", "light", "glass", "compact"]
        ThemeMenu.Add(NameOf(t), ((name, *) => SetTheme(name)).Bind(t))
    LookMenu.Add(Tr("Theme", "Motyw"), ThemeMenu)
    SizeMenu := Menu()
    for sz in [70, 85, 100]
        SizeMenu.Add(sz "%", ((p, *) => SetHudSize(p)).Bind(sz))
    LookMenu.Add(Tr("Size", "Rozmiar"), SizeMenu)
    AccentMenu := Menu()
    for a in ["profile", "app", "wallpaper"]
        AccentMenu.Add(NameOf(a), ((name, *) => SetAccentSource(name)).Bind(a))
    LookMenu.Add(Tr("Accent colour from", "Kolor akcentu z"), AccentMenu)
    LookMenu.Add("Language · Język", LangMenu)
    LookMenu.Add()
    LookMenu.Add(Tr("Reset position", "Przywróć położenie"), (*) => (HudResetPos()))
    A_TrayMenu.Add(Tr("Look", "Wygląd"), LookMenu)
    ; Tools: profiles, pad and diagnostics
    ToolsMenu := Menu()
    ToolsMenu.Add(Tr("Export current profile…", "Eksportuj bieżący profil…"), ExportProfile)
    ToolsMenu.Add(Tr("Import profile…", "Importuj profil…"), ImportProfile)
    ToolsMenu.Add()
    ToolsMenu.Add(Tr("Flash pad…", "Zaprogramuj pad…"), FlashPad)
    ToolsMenu.Add(Tr("Diagnostic report…", "Raport diagnostyczny…"), ShowReport)
    ToolsMenu.Add(Tr("Button preview (debug)", "Podgląd przycisków (diagnostyka)"), ToggleDebug)
    ToolsMenu.Add()
    ToolsMenu.Add(Tr("Edit profiles.ini", "Edytuj profiles.ini"), (*) => Run('notepad.exe "' ConfigPath '"'))
    ToolsMenu.Add(Tr("Check for updates", "Sprawdź aktualizacje"), CheckUpdate)
    A_TrayMenu.Add(Tr("Tools", "Narzędzia"), ToolsMenu)
    A_TrayMenu.Add(Tr("How it works…", "Jak to działa…"), ShowWelcome)
    A_TrayMenu.Add()
    A_TrayMenu.Add(Tr("Reload", "Uruchom ponownie"), (*) => Reload())
    A_TrayMenu.Add(Tr("Exit", "Zakończ"), (*) => ExitApp())
}
; stdout for the command line modes (a GUI exe has none unless redirected: do not raise an error then)
CliOut(s) {
    try FileAppend(s, "*")
}

; ---------- start with Windows: a shortcut in the user's Startup folder ----------
AutostartLink() => A_Startup "\MacroPad.lnk"

IsAutostart() => FileExist(AutostartLink()) != ""

SetAutostart(on) {
    lnk := AutostartLink()
    try {
        if on {
            if A_IsCompiled
                FileCreateShortcut(A_ScriptFullPath, lnk, A_ScriptDir, "", "MacroPad profiles")
            else
                FileCreateShortcut(A_AhkPath, lnk, A_ScriptDir, '"' A_ScriptFullPath '"', "MacroPad profiles"
                    , FileExist(A_ScriptDir "\assets\macropad.ico") ? A_ScriptDir "\assets\macropad.ico" : "")
        } else if FileExist(lnk)
            FileDelete(lnk)
    } catch as e {
        MsgBox(Format(Tr("Could not change the Startup shortcut:`n{1}", "Nie udało się zmienić skrótu w Autostarcie:`n{1}"), e.Message), "MacroPad", 0x10)
    }
}

ToggleAutostart(*) {
    SetAutostart(!IsAutostart())
    UpdateTray()
    Toast(IsAutostart() ? Tr("MacroPad will start with Windows", "MacroPad będzie uruchamiać się z Windows") : Tr("MacroPad will not start with Windows", "MacroPad nie będzie uruchamiać się z Windows"))
}

; names of the themes and accent sources as shown on the screen (profiles.ini keeps the English words)
NameOf(v) {
    names := Map("dark", Tr("dark", "ciemny"), "light", Tr("light", "jasny"), "glass", Tr("glass", "szkło"), "compact", Tr("compact", "zwarty"),
                 "profile", Tr("profile", "profilu"), "app", Tr("app", "programu"), "wallpaper", Tr("wallpaper", "tapety"))
    return names.Has(v) ? names[v] : v
}

NamesOf(list) {
    out := []
    for v in list
        out.Push(NameOf(v))
    return out
}

SetLanguage(code) {
    lines := ReadLines()
    IniSetLines(lines, "settings", "Language", code)
    if CommitLines(lines) {
        SaveState()
        Reload()
    }
}

SetTheme(t) {
    global Theme
    Theme := t
    SaveState()
    UpdateTray()
    HudShow()
}

SetAccentSource(src) {
    global AccentSource
    AccentSource := src
    SaveState()
    UpdateTray()
    HudShow()
}

; ---------- vector icons for keys: label "[mic] Mute" ----------
; primitives in a 24x24 box: L line, P filled polygon, R round-rect outline, A arc, C filled circle
InitIcons() {
    spk := ["P", 3, 9, 8, 9, 13, 5, 13, 19, 8, 15, 3, 15]
    Icons["mic"] := [["R", 9, 3, 6, 11, 3], ["A", 12, 11, 7, 0, 180], ["L", 12, 18, 12, 21], ["L", 9, 21, 15, 21]]
    Icons["cam"] := [["R", 2, 6, 14, 12, 3], ["P", 17, 10, 22, 7, 22, 17, 17, 14]]
    Icons["hand"] := [["R", 7, 11, 10, 10, 4], ["L", 9, 11, 9, 5], ["L", 12, 11, 12, 3], ["L", 15, 11, 15, 5], ["L", 7, 15, 4, 12]]
    Icons["prev"] := [["L", 6, 5, 6, 19], ["P", 19, 5, 9, 12, 19, 19]]
    Icons["next"] := [["L", 18, 5, 18, 19], ["P", 5, 5, 15, 12, 5, 19]]
    Icons["play"] := [["P", 7, 4, 7, 20, 19, 12]]
    Icons["playpause"] := [["P", 3, 5, 3, 19, 12, 12], ["L", 16, 6, 16, 18], ["L", 21, 6, 21, 18]]
    Icons["pause"] := [["L", 8, 5, 8, 19], ["L", 16, 5, 16, 19]]
    Icons["mute"] := [spk, ["L", 16, 9, 22, 15], ["L", 22, 9, 16, 15]]
    Icons["volup"] := [spk, ["A", 13, 12, 5, -50, 100], ["A", 13, 12, 9, -50, 100]]
    Icons["voldown"] := [spk, ["A", 13, 12, 5, -50, 100]]
    Icons["share"] := [["R", 3, 4, 18, 12, 2], ["L", 12, 16, 12, 20], ["L", 8, 20, 16, 20]]
    Icons["close"] := [["L", 6, 6, 18, 18], ["L", 18, 6, 6, 18]]
    Icons["tab"] := [["R", 3, 6, 18, 13, 2], ["L", 3, 10, 21, 10]]
    Icons["copy"] := [["R", 8, 8, 12, 12, 2], ["R", 4, 4, 12, 12, 2]]
    Icons["paste"] := [["R", 5, 5, 14, 16, 2], ["R", 9, 3, 6, 4, 1]]
    Icons["rec"] := [["C", 12, 12, 7]]
    Icons["micoff"] := [["R", 9, 3, 6, 11, 3], ["A", 12, 11, 7, 0, 180], ["L", 12, 18, 12, 21], ["L", 9, 21, 15, 21], ["L", 4, 3, 20, 21]]
}

; ---------- adaptive icons: they follow the real state ----------
; Is something audible on the default output? Sampled every 300 ms; "playing" holds for 1.5 s.
SampleAudio() {
    global AudioMeter, AudioMeterT, LastSound, PlayAssumeT
    try {
        if (!AudioMeter || A_TickCount - AudioMeterT > 60000) {   ; the default device can change
            enum := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
            dev := 0
            ComCall(4, enum, "UInt", 0, "UInt", 1, "Ptr*", &dev)
            iid := Buffer(16)
            DllCall("ole32\CLSIDFromString", "WStr", "{C02216F6-8C67-4B5B-9D00-D008E73E0064}", "Ptr", iid)
            m := 0
            ComCall(3, dev, "Ptr", iid, "UInt", 23, "Ptr", 0, "Ptr*", &m)
            AudioMeter := m
            AudioMeterT := A_TickCount
        }
        pk := 0.0
        ComCall(3, AudioMeter, "Float*", &pk)
        now := (pk > 0.001)
        if now
            LastSound := A_TickCount
        if PlayAssumeT {                       ; our own press: drop the assumption once reality agrees
            if (now = PlayAssume) {
                PlayAssumeT := 0
                if !now
                    LastSound := 0
            } else if (A_TickCount - PlayAssumeT > 1500) {
                PlayAssumeT := 0
            }
        }
    } catch {
        AudioMeter := 0
    }
}

; Pressing a play/pause key flips the icon at once; the meter confirms (or corrects) it within ~0.1-1.5 s.
IsPlaying() => PlayAssumeT ? PlayAssume : (A_TickCount - LastSound < 700)

NoteToggle(btn) {
    global PlayAssume, PlayAssumeT
    if (IconFor(btn) = "playpause") {
        PlayAssume := !IsPlaying()
        PlayAssumeT := A_TickCount
    }
}

; re-render shortly after an action: the mute / volume state has changed by then
HudRefresh() {
    if (HudAlpha > 1) {
        HudRender()
        HudPresent()
    }
}
HudRefresh2() => HudRefresh()

MicMuted() {
    try
        return SoundGetMute(, "Microphone")
    catch
        return false
}

; The icon actually drawn for a label icon, plus an optional colour override (-1 = none).
AdaptIcon(name, &col) {
    col := -1
    switch StrLower(name) {
        case "playpause":
            return IsPlaying() ? "pause" : "play"
        case "mute":
            if CurrentMute() {
                col := 0xF85149
                return "mute"
            }
            return CurrentVol() < 40 ? "voldown" : "volup"
        case "mic":
            if MicMuted() {
                col := 0xF85149
                return "micoff"
            }
    }
    return name
}

SetHudSize(pct) {
    global HudSize, HudScale
    HudSize := pct
    HudScale := A_ScreenDPI / 96 * HudSize / 100
    SaveState()
    UpdateTray()
    HudShow()
}

GLine(argb, w, x1, y1, x2, y2) {
    pen := GPen(argb, w)
    DllCall("gdiplus\GdipDrawLine", "Ptr", HudG, "Ptr", pen, "Float", x1, "Float", y1, "Float", x2, "Float", y2)
    DllCall("gdiplus\GdipDeletePen", "Ptr", pen)
}

GPoly(argb, pts) {
    n := pts.Length // 2
    buf := Buffer(8 * n)
    Loop n {
        NumPut("Float", pts[2 * A_Index - 1], buf, 8 * (A_Index - 1))
        NumPut("Float", pts[2 * A_Index], buf, 8 * (A_Index - 1) + 4)
    }
    br := GBrush(argb)
    DllCall("gdiplus\GdipFillPolygon", "Ptr", HudG, "Ptr", br, "Ptr", buf, "Int", n, "Int", 0)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

DrawIcon(name, cx, cy, size, argb) {
    k := size / 24
    ox := cx - size / 2
    oy := cy - size / 2
    w := 2 * k
    for p in Icons[name] {
        switch p[1] {
            case "L": GLine(argb, w, ox + p[2] * k, oy + p[3] * k, ox + p[4] * k, oy + p[5] * k)
            case "P":
                pts := []
                i := 2
                while (i < p.Length) {
                    pts.Push(ox + p[i] * k, oy + p[i + 1] * k)
                    i += 2
                }
                GPoly(argb, pts)
            case "R": StrokeRound(argb, w, ox + p[2] * k, oy + p[3] * k, p[4] * k, p[5] * k, p[6] * k)
            case "A": StrokeArc(argb, w, ox + p[2] * k, oy + p[3] * k, p[4] * k, p[5], p[6])
            case "C": FillCircle(argb, ox + p[2] * k, oy + p[3] * k, p[4] * k)
        }
    }
}

; ---------- accent colour from the active app's icon or the wallpaper ----------
; dominant saturated colour of an image (GDI+ image pointer), or -1
SampleColor(img) {
    bmp := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 16, "Int", 16, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    gr := 0
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &gr)
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", gr, "Int", 7)
    DllCall("gdiplus\GdipDrawImageRectI", "Ptr", gr, "Ptr", img, "Int", 0, "Int", 0, "Int", 16, "Int", 16)
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
    sr := 0.0, sg := 0.0, sb := 0.0, sw := 0.0
    Loop 16 {
        y := A_Index - 1
        Loop 16 {
            x := A_Index - 1
            argb := 0
            DllCall("gdiplus\GdipBitmapGetPixel", "Ptr", bmp, "Int", x, "Int", y, "UInt*", &argb)
            a := (argb >> 24) & 255
            r := (argb >> 16) & 255
            g := (argb >> 8) & 255
            b := argb & 255
            mx := Max(r, g, b)
            mn := Min(r, g, b)
            sat := (mx = 0) ? 0 : (mx - mn) / mx
            wt := (a / 255) * (sat ** 2 + 0.02) * ((mx > 40) ? 1 : 0.1)
            sr += r * wt
            sg += g * wt
            sb += b * wt
            sw += wt
        }
    }
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    if (sw < 0.05)
        return -1
    c := (Round(sr / sw) << 16) | (Round(sg / sw) << 8) | Round(sb / sw)
    if (Max(Round(sr / sw), Round(sg / sw), Round(sb / sw)) < 150)
        c := Lerp(c, 0xFFFFFF, 0.35)          ; keep it readable on the dark panel
    return c
}

AppAccent() {
    path := ""
    try path := WinGetProcessPath("A")
    if (path = "" || HasValue(IgnoreExes, ActiveExe()))
        return -1
    if AccentCache.Has(path)
        return AccentCache[path]
    c := -1
    h := DllCall("shell32\ExtractIconW", "Ptr", 0, "WStr", path, "UInt", 0, "Ptr")
    if (h > 1) {
        bmp := 0
        DllCall("gdiplus\GdipCreateBitmapFromHICON", "Ptr", h, "Ptr*", &bmp)
        if bmp {
            c := SampleColor(bmp)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
        }
        DllCall("DestroyIcon", "Ptr", h)
    }
    AccentCache[path] := c
    return c
}

WallAccent() {
    path := ""
    try path := RegRead("HKCU\Control Panel\Desktop", "WallPaper", "")
    if (path = "" || !FileExist(path))
        return -1
    key := path "|" FileGetTime(path, "M")
    if AccentCache.Has(key)
        return AccentCache[key]
    c := -1
    img := 0
    DllCall("gdiplus\GdipLoadImageFromFile", "WStr", path, "Ptr*", &img)
    if img {
        c := SampleColor(img)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", img)
    }
    AccentCache[key] := c
    return c
}

; ---------- pad detection and tray icon ----------
PadCheck() {
    global PadPresent, PadWmi
    present := PadPresent
    try {
        if !IsObject(PadWmi)
            PadWmi := ComObjGet("winmgmts:")
        q := PadWmi.ExecQuery("SELECT DeviceID FROM Win32_PnPEntity WHERE DeviceID LIKE 'USB\\" PadVidPid "%'")
        present := (q.Count > 0) ? 1 : 0
    } catch {
        return
    }
    if (present = PadPresent)
        return
    was := PadPresent
    PadPresent := present
    UpdateTray()
    if (was != -1)
        HudShow()                      ; the HUD shows the new connection state
}

; round tray icon in the profile colour; grey ring with a slash while the pad is missing
TrayIcon() {
    global TrayHicon, HudG
    if !GdipToken
        return
    bmp := 0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", 32, "Int", 32, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
    gr := 0
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &gr)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", gr, "Int", 4)
    old := HudG
    HudG := gr
    ; the app icon in miniature (knob above three keys); the accent is the profile colour, grey without a pad
    lit := (PadPresent = 0) ? 0xFF8B949E : Col(0xFF, AccentOf(Profile))
    FillRound(0xFF161C27, 0, 0, 32, 32, 7)
    StrokeArc(0x50FFFFFF, 3.8, 16, 11.5, 7.6, 135, 270)
    StrokeArc(lit, 3.8, 16, 11.5, 7.6, 135, 200)
    FillCircle(0xFFF0F4FA, 16, 11.5, 2.8)
    for i, kx in [3, 12, 21]
        FillRound(i = 2 ? lit : 0xFFE4E9F1, kx, 22, 8, 7, 2)
    if (PadPresent = 0)
        GLine(0xFFF85149, 3.5, 5, 27, 27, 5)
    HudG := old
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gr)
    hicon := 0
    DllCall("gdiplus\GdipCreateHICONFromBitmap", "Ptr", bmp, "Ptr*", &hicon)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    if hicon {
        TraySetIcon("HICON:*" hicon)
        if TrayHicon
            DllCall("DestroyIcon", "Ptr", TrayHicon)
        TrayHicon := hicon
    }
}

; ---------- flash the key map from the tray ----------
FindTool() {
    for p in [A_ScriptDir "\tools\ch57x-keyboard-tool.exe", A_ScriptDir "\ch57x-keyboard-tool.exe",
              EnvGet("LOCALAPPDATA") "\Temp\ch57x-tool\bin\ch57x-keyboard-tool.exe"]
        if FileExist(p)
            return p
    return ""
}

FlashPad(*) {
    tool := FindTool()
    cfg := A_ScriptDir "\ch57x-config.yaml"
    if (tool = "" || !FileExist(cfg)) {
        MsgBox(Tr("ch57x-keyboard-tool.exe or ch57x-config.yaml was not found next to the program.`nRun scripts\install.ps1 once.", "Obok programu nie ma ch57x-keyboard-tool.exe albo ch57x-config.yaml.`nUruchom raz scripts\install.ps1."), "MacroPad", 0x10)
        return
    }
    if (MsgBox(Tr("Write the key map (F13-F18) to the pad now?`nKeep the pad plugged in. This takes up to 25 s.", "Zapisać teraz mapę klawiszy (F13-F18) w padzie?`nNie odłączaj pada. To trwa do 25 s."), "MacroPad", 0x24) != "Yes")
        return
    log := A_Temp "\macropad-flash.log"
    try FileDelete(log)
    Toast(Tr("Flashing the pad…", "Programuję pad…"))
    Run(A_ComSpec ' /c ""' tool '" upload < "' cfg '" > "' log '" 2>&1"', A_ScriptDir, "Hide", &pid)
    t0 := A_TickCount
    while (ProcessExist(pid) && A_TickCount - t0 < 25000)
        Sleep(200)
    if ProcessExist(pid) {
        RunWait(A_ComSpec " /c taskkill /F /T /PID " pid, , "Hide")
        MsgBox(Tr("The flash timed out after 25 s (the USB driver can hang).`nUnplug and replug the pad, then try again.", "Programowanie nie skończyło się w 25 s (sterownik USB może się zawiesić).`nOdłącz pad, podłącz go i spróbuj ponownie."), "MacroPad", 0x30)
        return
    }
    out := FileExist(log) ? Trim(FileRead(log)) : ""
    MsgBox(out = "" ? Tr("Done.", "Gotowe.") : out, Tr("Flash result", "Wynik programowania"), 0x40)
}

; ---------- diagnostic report ----------
BuildReport() {
    r := "macropad " Version " (" (A_IsCompiled ? "exe" : "ahk") ")`n"
    r .= "AutoHotkey " A_AhkVersion ", Windows " A_OSVersion "`n"
    r .= "Pad: " (PadPresent = 1 ? "connected" : PadPresent = 0 ? "not found" : "unknown") "`n"
    r .= "Profile: " Profile ", mode " CurrentMode(Profile) ", theme " Theme ", hud " HudMode
    r .= ", accent " AccentSource ", auto-switch " (AutoSwitch ? "on" : "off") "`n"
    r .= "Profiles: " Setting("Order") "`n"
    errs := Validate(Cfg)
    r .= "Config: " (errs.Length ? errs[1] : "OK") "`n`nLast actions (time profile/mode button [app] action):`n"
    for a in ActionLog
        r .= a "`n"
    return r
}

ShowReport(*) {
    global RG
    if IsObject(RG)
        RG.Destroy()
    RG := Gui("+AlwaysOnTop", Tr("MacroPad diagnostic report", "Raport diagnostyczny MacroPad"))
    RG.SetFont("s9", "Consolas")
    ed := RG.AddEdit("w640 r20 ReadOnly -Wrap +HScroll", BuildReport())
    RG.SetFont("s10", "Segoe UI")
    RG.AddText("xm w640 cGray", Tr("Review it first: it lists the apps in the foreground when you pressed keys.", "Najpierw go przejrzyj: są w nim programy, które były na wierzchu, gdy naciskano klawisze."))
    bCopy := RG.AddButton("xm", Tr("Copy", "Kopiuj"))
    bIssue := RG.AddButton("x+8", Tr("Open GitHub issues", "Otwórz zgłoszenia na GitHubie"))
    bCopy.OnEvent("Click", (*) => (A_Clipboard := ed.Value, Toast(Tr("Report copied", "Raport skopiowany"))))
    bIssue.OnEvent("Click", (*) => Run("https://github.com/pi0trdotsys/macropad-profiles/issues/new"))
    RG.Show()
}

; ---------- HUD placement: the monitor with the active window; hide over full screen ----------
ActiveMonitorArea(&l, &t, &r, &b) {
    try {
        WinGetPos(&x, &y, &w, &h, "A")
        cx := x + w // 2
        cy := y + h // 2
        Loop MonitorGetCount() {
            MonitorGet(A_Index, &ml, &mt, &mr, &mb)
            if (cx >= ml && cx < mr && cy >= mt && cy < mb) {
                MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
                return
            }
        }
    }
    MonitorGetWorkArea(MonitorGetPrimary(), &l, &t, &r, &b)
}

; A window with no caption that covers a whole monitor (games, F11 video, presentations).
IsFullscreen() {
    try {
        hwnd := WinExist("A")
        if !hwnd
            return false
        cls := WinGetClass(hwnd)
        if (cls = "Progman" || cls = "WorkerW" || cls = "Shell_TrayWnd")
            return false
        if (WinGetStyle(hwnd) & 0xC00000)
            return false
        WinGetPos(&x, &y, &w, &h, hwnd)
        Loop MonitorGetCount() {
            MonitorGet(A_Index, &ml, &mt, &mr, &mb)
            if (x <= ml && y <= mt && x + w >= mr && y + h >= mb)
                return true
        }
    }
    return false
}

; ---------- profiles.ini text editing (keeps comments and layout) ----------
ReadLines() {
    lines := StrSplit(FileRead(ConfigPath, "UTF-8"), "`n", "`r")
    while (lines.Length > 0 && lines[lines.Length] = "")
        lines.Pop()
    return lines
}

; s / e = first and last line of [name]; returns false when there is no such section
SectionRange(lines, name, &s, &e) {
    s := 0
    e := 0
    for i, rawLine in lines {
        t := Trim(rawLine)
        if !(SubStr(t, 1, 1) = "[" && SubStr(t, -1) = "]")
            continue
        if s {
            e := i - 1
            break
        }
        if (StrLower(Trim(SubStr(t, 2, StrLen(t) - 2))) = StrLower(name))
            s := i
    }
    if (s && !e)
        e := lines.Length
    return s > 0
}

KeyLineAt(lines, i, key) {
    t := Trim(lines[i])
    p := InStr(t, "=")
    return (p && SubStr(t, 1, 1) != ";" && SubStr(t, 1, 1) != "#" && StrLower(Trim(SubStr(t, 1, p - 1))) = StrLower(key))
}

IniSetLines(lines, sect, key, val) {
    if !SectionRange(lines, sect, &s, &e) {
        lines.Push("")
        lines.Push("[" sect "]")
        lines.Push(key "=" val)
        return
    }
    last := s
    Loop e - s {
        i := s + A_Index
        if (Trim(lines[i]) != "")
            last := i
        if KeyLineAt(lines, i, key) {
            lines[i] := key "=" val
            return
        }
    }
    lines.InsertAt(last + 1, key "=" val)
}

IniDeleteLines(lines, sect, key) {
    if !SectionRange(lines, sect, &s, &e)
        return
    Loop e - s {
        i := s + A_Index
        if KeyLineAt(lines, i, key) {
            lines.RemoveAt(i)
            return
        }
    }
}

; Validates the edited file as a whole, writes it, and refreshes the in-memory config.
CommitLines(lines) {
    global Cfg, ConfigStamp
    text := ""
    for rawLine in lines
        text .= rawLine "`n"
    errs := Validate(ParseIni(text))
    if (errs.Length > 0) {
        MsgBox(Format(Tr("Not saved:`n`n- {1}", "Nie zapisano:`n`n- {1}"), errs[1]), "MacroPad", 0x10)
        return false
    }
    try FileDelete(ConfigPath)
    FileAppend(text, ConfigPath, "UTF-8-RAW")
    Cfg := LoadConfig()
    ConfigStamp := FileGetTime(ConfigPath, "M")
    return true
}

; ---------- settings window ----------
BaseLayer() => Tr("(base)", "(zwykła)")
AnyApp() => Tr("(any app)", "(dowolny)")

SettingsKey(btn) {
    k := btn
    if (SGl.Text != BaseLayer() && SGl.Text != "")
        k .= "." SGl.Text
    app := Trim(SGapp.Text)
    if (app != "" && app != AnyApp())
        k .= "@" app
    return k
}

; Renders the HUD for the selected profile / layer / app into the preview picture.
SettingsPreview() {
    global Profile, Shifted, HudBackdrop, PreviewExe, PreviewN, PreviewFile
    prof := SGp.Text
    if (prof = "")
        return
    layer := SGl.Text
    app := Trim(SGapp.Text)
    oldP := Profile
    oldS := Shifted
    oldBD := HudBackdrop
    oldIdx := ModeIdx.Has(prof) ? ModeIdx[prof] : 1
    Profile := prof
    Shifted := (layer = "Shift")
    PreviewExe := (app = AnyApp()) ? "" : app
    for i, m in ModeList(prof)
        if (m = layer)
            ModeIdx[prof] := i
    HudBackdrop := Col(0xFF, 0x0D1117)
    PreviewN += 1
    f := A_Temp "\macropad-preview-" PreviewN ".png"
    try {
        HudRender()
        HudSavePng(f)
    }
    Profile := oldP
    Shifted := oldS
    PreviewExe := ""
    ModeIdx[prof] := oldIdx
    HudBackdrop := oldBD
    HudRender()
    if FileExist(f) {
        SGpic.Value := "*w" Round(460 * A_ScreenDPI / 96) " *h-1 " f
        if (PreviewFile != "")
            try FileDelete(PreviewFile)
        PreviewFile := f
    }
}

ShowSettings(*) {
    global SG, SGp, SGl, SGacc, SGlv, SGact, SGlbl, SGapp, SGpic, SGnav, SGpages, SGth, SGsz, SGvis, SGas, SGcol, SGart, SGsnd, SGfs, SGauto
    if IsObject(SG) {
        SG.Show()
        return
    }
    SG := Gui("+AlwaysOnTop", Tr("MacroPad settings", "Ustawienia MacroPad"))
    SG.BackColor := "11151B"
    SG.MarginX := 0
    SG.MarginY := 0
    SG.SetFont("s15 cFFFFFF", UIFont(true))
    SG.AddText("x24 y20 w140 BackgroundTrans", "MacroPad")
    SG.SetFont("s10 cE6EDF3", UIFont())
    ; sidebar
    SGnav := []
    for i, nm in [Tr("Buttons", "Przyciski"), Tr("Look", "Wygląd"), Tr("Advanced", "Więcej")] {
        c := SG.AddText("x12 y" (74 + (i - 1) * 42) " w152 h34 +0x200 Background11151B", "   " nm)
        c.OnEvent("Click", SettingsNav.Bind(i))
        SGnav.Push(c)
    }
    SG.AddText("x176 y0 w1 h640 Background232A33", "")
    ; the live preview is always on top of every page
    SGpic := SG.AddPicture("x200 y20 w460 h260", "")
    SG.SetFont("s9 c8B949E", UIFont())
    SG.AddText("x200 y286 w460 BackgroundTrans", Tr("Live preview. It follows everything you change here.", "Podgląd na żywo. Pokazuje każdą zmianę, którą tu robisz."))
    SG.SetFont("s10 cE6EDF3", UIFont())

    ; page 1: the button editor
    n0 := CtlCount()
    SG.AddText("x200 y324 BackgroundTrans", Tr("Profile", "Profil"))
    SGp := SG.AddDropDownList("x+8 w140", ProfileOrder)
    SG.AddText("x+16 BackgroundTrans", Tr("Layer", "Warstwa"))
    SGl := SG.AddDropDownList("x+8 w" (Lang = "pl" ? 100 : 120))
    SG.AddText("x+16 BackgroundTrans", Tr("App", "Program"))
    apps := [AnyApp()]
    if Cfg.Has("apps")
        for exe, p in Cfg["apps"]
            apps.Push(exe)
    SGapp := SG.AddComboBox("x+8 w" (Lang = "pl" ? 106 : 130) " Choose1", apps)
    SG.AddText("x+16 BackgroundTrans", Tr("Accent", "Akcent"))
    SGacc := SG.AddEdit("x+8 w76")
    bAcc := SG.AddButton("x+6", Tr("Set", "Ustaw"))
    SGlv := SG.AddListView("x200 y362 w700 r6 -Multi Background1B2028 cE6EDF3", [Tr("Button", "Przycisk"), Tr("Action", "Akcja"), Tr("Label", "Podpis")])
    SG.AddText("x200 y+12 BackgroundTrans", Tr("Action", "Akcja"))
    SGact := SG.AddEdit("x+8 w330")
    SG.AddText("x+12 BackgroundTrans", Tr("Label", "Podpis"))
    SGlbl := SG.AddEdit("x+8 w120")
    bApply := SG.AddButton("x200 y+12 Default", Tr("Apply", "Zapisz"))
    bClear := SG.AddButton("x+8", Tr("Clear", "Wyczyść"))
    SG.SetFont("s9 c8B949E", UIFont())
    SG.AddText("x+16 yp+6 w420 BackgroundTrans", Tr("Exact keys only. Per-app overrides: edit profiles.ini (tray, Tools).", "Tylko dokładne klucze. Wyjątki dla programów: plik profiles.ini (menu, Narzędzia)."))
    SG.SetFont("s10 cE6EDF3", UIFont())
    n1 := CtlCount()

    ; page 2: look
    SG.AddText("x200 y330 w120 BackgroundTrans", Tr("Theme", "Motyw"))
    SGth := SG.AddDropDownList("x330 y326 w180", NamesOf(ThemeIds))
    SG.AddText("x200 y372 w120 BackgroundTrans", Tr("Size", "Rozmiar"))
    SGsz := SG.AddDropDownList("x330 y368 w180", ["70%", "85%", "100%"])
    SG.AddText("x200 y414 w120 BackgroundTrans", Tr("Visibility", "Widoczność"))
    SGvis := SG.AddDropDownList("x330 y410 w180", [Tr("Auto-hide", "Znika sam"), Tr("Always visible", "Zawsze widoczny"), Tr("Off", "Wyłączony")])
    SG.AddText("x200 y456 w120 BackgroundTrans", Tr("Accent from", "Akcent z"))
    SGas := SG.AddDropDownList("x330 y452 w180", NamesOf(AccentIds))
    try SGth.Choose(NameOf(Theme))
    try SGsz.Choose(HudSize "%")
    SGvis.Choose(HudMode = "pinned" ? 2 : (HudMode = "off" ? 3 : 1))
    try SGas.Choose(NameOf(AccentSource))
    for c in [SGth, SGsz, SGvis, SGas]
        c.OnEvent("Change", SettingsLook)
    n2 := CtlCount()

    ; page 3: advanced
    SGcol := SG.AddCheckbox("x200 y328 w500 Checked" HudCollapse, Tr("Shrink the pinned HUD into a pill when idle", "Zwijaj przypięty panel, gdy go nie używasz"))
    SGart := SG.AddCheckbox("x200 y364 w500 Checked" AlbumArt, Tr("Take the accent colour from the album cover (Media profile)", "Bierz kolor akcentu z okładki albumu (profil Media)"))
    SGsnd := SG.AddCheckbox("x200 y400 w500 Checked" SoundOn, Tr("Beep on profile change and long press", "Sygnał przy zmianie profilu i długim naciśnięciu"))
    SGfs := SG.AddCheckbox("x200 y436 w500 Checked" HudFullscreen, Tr("Show the HUD over full-screen apps", "Pokazuj panel nad programami na pełnym ekranie"))
    SGauto := SG.AddCheckbox("x200 y472 w500 Checked" IsAutostart(), Tr("Start MacroPad with Windows", "Uruchamiaj MacroPad razem z Windows"))
    SGauto.OnEvent("Click", (c, *) => (SetAutostart(c.Value), UpdateTray()))
    bIni := SG.AddButton("x200 y522 w160", Tr("Edit profiles.ini", "Edytuj profiles.ini"))
    bIni.OnEvent("Click", (*) => Run('notepad.exe "' ConfigPath '"'))
    for pr in [[SGcol, "HudCollapse"], [SGart, "AlbumArt"], [SGsnd, "Sound"], [SGfs, "HudInFullscreen"]]
        pr[1].OnEvent("Click", SettingsToggle.Bind(pr[2]))
    n3 := CtlCount()

    SGpages := [[n0, n1], [n1, n2], [n2, n3]]
    SGp.OnEvent("Change", SettingsFill)
    SGl.OnEvent("Change", SettingsRefresh)
    SGapp.OnEvent("Change", SettingsRefresh)
    SGlv.OnEvent("ItemSelect", SettingsPick)
    bApply.OnEvent("Click", SettingsApply)
    bClear.OnEvent("Click", SettingsClear)
    bAcc.OnEvent("Click", SettingsAccent)
    SG.OnEvent("Close", SettingsClose)
    try SGp.Choose(Profile)
    if !SGp.Value
        SGp.Choose(1)
    SettingsDark()
    SettingsFill()
    SettingsNav(1)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", SG.Hwnd, "Int", 20, "Int*", 1, "Int", 4)   ; dark title bar
    SG.Show("w930 h620")
}

CtlCount() {
    n := 0
    for c in SG
        n += 1
    return n
}

; dark look for the standard controls
SettingsDark() {
    for c in SG {
        theme := ""
        switch c.Type {
            case "DDL", "ComboBox", "Edit": theme := "DarkMode_CFD"
            case "ListView", "Button", "CheckBox": theme := "DarkMode_Explorer"
        }
        if (theme != "")
            try DllCall("uxtheme\SetWindowTheme", "Ptr", c.Hwnd, "Str", theme, "Ptr", 0)
        if (c.Type = "Edit")
            c.Opt("Background1B2028 cE6EDF3")
    }
    hdr := SendMessage(0x101F, 0, 0, SGlv)       ; LVM_GETHEADER: dark column header too
    try DllCall("uxtheme\SetWindowTheme", "Ptr", hdr, "Str", "DarkMode_ItemsView", "Ptr", 0)
    SendMessage(0x1001, 0, 0x28201B, SGlv)       ; LVM_SETBKCOLOR (BGR)
    SendMessage(0x1026, 0, 0x28201B, SGlv)       ; LVM_SETTEXTBKCOLOR
    SendMessage(0x1024, 0, 0xF3EDE6, SGlv)       ; LVM_SETTEXTCOLOR
}

SettingsNav(page, *) {
    for i, c in SGnav {
        c.Opt(i = page ? "Background232B36 cFFFFFF" : "Background11151B cB8C0CC")
        c.Redraw()
    }
    idx := 0
    for c in SG {
        idx += 1
        for k, r in SGpages {
            if (idx > r[1] && idx <= r[2])
                c.Visible := (k = page)
        }
    }
}

SettingsLook(ctrl, *) {
    if (ctrl = SGth)
        SetTheme(ThemeIds[SGth.Value])
    else if (ctrl = SGsz)
        SetHudSize(Integer(StrReplace(SGsz.Text, "%")))
    else if (ctrl = SGvis)
        SetHudMode(SGvis.Value = 2 ? "pinned" : (SGvis.Value = 3 ? "off" : "auto"))
    else if (ctrl = SGas)
        SetAccentSource(AccentIds[SGas.Value])
    SettingsPreview()
}

SettingsToggle(key, ctrl, *) {
    global HudCollapse, AlbumArt, SoundOn, HudFullscreen
    on := ctrl.Value
    lines := ReadLines()
    IniSetLines(lines, "settings", key, on ? "1" : "0")
    CommitLines(lines)
    switch key {
        case "HudCollapse": HudCollapse := on
        case "AlbumArt": AlbumArt := on
        case "Sound": SoundOn := on
        case "HudInFullscreen": HudFullscreen := on
    }
    HudShow()
    SettingsPreview()
}
SettingsClose(*) {
    global SG
    SG.Destroy()
    SG := ""
}

SettingsFill(*) {
    prof := SGp.Text
    layers := [BaseLayer()]
    for m in ModeList(prof)
        layers.Push(m)
    layers.Push("Shift")
    layers.Push("Double")
    old := SGl.Text
    SGl.Delete()
    SGl.Add(layers)
    try SGl.Choose(old)
    if !SGl.Value
        SGl.Choose(1)
    SGacc.Value := Cfg[prof].Has("Accent") ? Cfg[prof]["Accent"] : ""
    SettingsRefresh()
}

SettingsRefresh(*) {
    prof := SGp.Text
    SGlv.Delete()
    for btn in Buttons {
        key := SettingsKey(btn)
        parts := SplitLabel(Cfg[prof].Has(key) ? Cfg[prof][key] : "")
        SGlv.Add(, btn, parts[1], parts[2])
    }
    SGlv.ModifyCol(1, 60)
    SGlv.ModifyCol(2, 320)
    SGlv.ModifyCol(3, 150)
    SGact.Value := ""
    SGlbl.Value := ""
    SettingsPreview()
}

SettingsPick(ctrl, item, selected) {
    if !selected
        return
    SGact.Value := ctrl.GetText(item, 2)
    SGlbl.Value := ctrl.GetText(item, 3)
}

SettingsApply(*) {
    row := SGlv.GetNext()
    if !row {
        MsgBox(Tr("Select a button in the list first.", "Najpierw wybierz przycisk z listy."), "MacroPad", 0x40)
        return
    }
    btn := SGlv.GetText(row, 1)
    act := Trim(SGact.Value)
    lbl := Trim(SGlbl.Value)
    lines := ReadLines()
    if (act = "")
        IniDeleteLines(lines, SGp.Text, SettingsKey(btn))
    else
        IniSetLines(lines, SGp.Text, SettingsKey(btn), act (lbl != "" ? " | " lbl : ""))
    if CommitLines(lines) {
        SettingsRefresh()
        Toast(Format(Tr("Saved: {1} {2}", "Zapisano: {1} {2}"), SGp.Text, SettingsKey(btn)))
    }
}

SettingsClear(*) {
    SGact.Value := ""
    SGlbl.Value := ""
    SettingsApply()
}

SettingsAccent(*) {
    v := Trim(SGacc.Value)
    lines := ReadLines()
    if (v = "")
        IniDeleteLines(lines, SGp.Text, "Accent")
    else
        IniSetLines(lines, SGp.Text, "Accent", v)
    if CommitLines(lines)
        HudShow()
}

; ---------- export / import a single profile ----------
ExportProfile(*) {
    lines := ReadLines()
    if !SectionRange(lines, Profile, &s, &e)
        return
    f := FileSelect("S16", A_Desktop "\" StrReplace(Profile, " ", "-") ".macropad.ini", Format(Tr("Export profile '{1}'", "Eksportuj profil „{1}”"), Profile), Tr("Profile (*.ini)", "Profil (*.ini)"))
    if (f = "")
        return
    out := "; macropad-profiles: profile '" Profile "'`n; Import it from the tray menu.`n`n"
    Loop e - s + 1
        out .= lines[s + A_Index - 1] "`n"
    try FileDelete(f)
    FileAppend(out, f, "UTF-8-RAW")
    Toast(Format(Tr("Exported: {1}", "Wyeksportowano: {1}"), Profile))
}

ImportProfile(*) {
    f := FileSelect(3, A_Desktop, Tr("Import profile", "Importuj profil"), Tr("Profile (*.ini)", "Profil (*.ini)"))
    if (f = "")
        return
    text := FileRead(f, "UTF-8")
    imp := ParseIni(text)
    src := StrSplit(text, "`n", "`r")
    names := []
    for n, v in imp
        if (n != "settings" && n != "apps")
            names.Push(n)
    if (names.Length = 0) {
        MsgBox(Tr("No profile found in that file.", "W tym pliku nie ma żadnego profilu."), "MacroPad", 0x10)
        return
    }
    lines := ReadLines()
    order := ListOf(Cfg["settings"], "Order")
    for n in names {
        SectionRange(src, n, &ss, &se)
        if SectionRange(lines, n, &s, &e) {
            if (MsgBox(Format(Tr("Profile '{1}' already exists. Replace it?", "Profil „{1}” już istnieje. Zastąpić go?"), n), "MacroPad", 0x24) != "Yes")
                return
            Loop e - s + 1
                lines.RemoveAt(s)
        }
        lines.Push("")
        Loop se - ss + 1
            lines.Push(src[ss + A_Index - 1])
        if !HasValue(order, n)
            order.Push(n)
    }
    joined := ""
    for n in order
        joined .= (joined = "" ? "" : ", ") n
    IniSetLines(lines, "settings", "Order", joined)
    if CommitLines(lines) {
        SaveState()
        Reload()
    }
}

; ---------- update check (only when you ask: one request to the GitHub releases API) ----------
VerCmp(a, b) {
    pa := StrSplit(a, ".")
    pb := StrSplit(b, ".")
    Loop Max(pa.Length, pb.Length) {
        x := A_Index <= pa.Length ? Integer("0" RegExReplace(pa[A_Index], "\D.*$")) : 0
        y := A_Index <= pb.Length ? Integer("0" RegExReplace(pb[A_Index], "\D.*$")) : 0
        if (x != y)
            return x > y ? 1 : -1
    }
    return 0
}

CheckUpdate(*) {
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.Open("GET", "https://api.github.com/repos/pi0trdotsys/macropad-profiles/releases/latest", false)
        req.SetRequestHeader("User-Agent", "macropad-profiles")
        req.Send()
        if (req.Status != 200)
            throw Error("HTTP " req.Status)
        if !RegExMatch(req.ResponseText, '"tag_name"\s*:\s*"v?([^"]+)"', &m)
            throw Error(Tr("no release found", "nie znaleziono wydania"))
        latest := m[1]
    } catch as e {
        MsgBox(Format(Tr("Could not check for updates:`n{1}", "Nie udało się sprawdzić aktualizacji:`n{1}"), e.Message), "MacroPad", 0x10)
        return
    }
    if (VerCmp(latest, Version) > 0) {
        if (MsgBox(Format(Tr("Version {1} is available (you have {2}).`nOpen the release page?", "Jest wersja {1} (masz {2}).`nOtworzyć stronę wydania?"), latest, Version), "MacroPad", 0x24) = "Yes")
            Run("https://github.com/pi0trdotsys/macropad-profiles/releases/latest")
    } else {
        MsgBox(Format(Tr("You are up to date ({1}).", "Masz najnowszą wersję ({1})."), Version), "MacroPad", 0x40)
    }
}

; ---------------- ONE DAEMON AT A TIME ----------------
; One daemon per script path. A named mutex makes two copies that start at the same moment (autostart plus a manual
; start) settle on exactly one: the newcomer asks the others to quit, waits for the mutex, and gives up if it cannot get it.
EnsureSingleInstance() {
    global SingleMutex
    name := "MacroPad_" StrReplace(StrReplace(A_ScriptFullPath, "\", "_"), ":", "")
    SingleMutex := DllCall("CreateMutex", "Ptr", 0, "Int", 1, "Str", name, "Ptr")
    if (A_LastError != 183) {                ; nobody else: still clean up copies that predate the mutex
        ReplaceOtherInstances()
        return
    }
    DllCall("CloseHandle", "Ptr", SingleMutex)
    ReplaceOtherInstances()
    Loop 40 {
        Sleep(100)
        h := DllCall("CreateMutex", "Ptr", 0, "Int", 1, "Str", name, "Ptr")
        if (A_LastError != 183) {
            SingleMutex := h
            return
        }
        DllCall("CloseHandle", "Ptr", h)
    }
    ExitApp()                                ; the other copy would not leave: do not run twice
}

ProcStart(pid) {
    h := DllCall("OpenProcess", "UInt", 0x1000, "Int", 0, "UInt", pid, "Ptr")
    if !h
        return 0
    t := Buffer(32, 0)
    DllCall("GetProcessTimes", "Ptr", h, "Ptr", t, "Ptr", t.Ptr + 8, "Ptr", t.Ptr + 16, "Ptr", t.Ptr + 24)
    DllCall("CloseHandle", "Ptr", h)
    return NumGet(t, 0, "Int64")
}

ReplaceOtherInstances() {
    DetectHiddenWindows True
    SetTitleMatchMode 2
    me := ProcessExist()
    for hwnd in WinGetList(A_ScriptFullPath " ahk_class AutoHotkey") {
        if (WinGetPID(hwnd) = me)
            continue
        if (ProcStart(WinGetPID(hwnd)) > ProcStart(me))      ; only copies that started before this one
            continue
        try PostMessage(0x111, 65405, 0, , "ahk_id " hwnd)   ; ID_FILE_EXIT
    }
    Sleep(300)
}

; ---------------- CONFIG WATCHER ----------------
WatchConfig() {
    global ConfigStamp
    try
        stamp := FileGetTime(ConfigPath, "M")
    catch
        return
    if (stamp = ConfigStamp)
        return
    ConfigStamp := stamp
    errs := Validate(LoadConfig())
    if (errs.Length > 0) {
        Toast("profiles.ini: " errs[1])
        return
    }
    SaveState()
    Reload()
}

; ============================================================
;  START
; ============================================================
if !FileExist(ConfigPath) {
    DirCreate(DataDir)
    if (Lang = "pl")                         ; the same profiles, only their names differ
        FileInstall("profiles.ini", ConfigPath, 0)
    else
        FileInstall("profiles.en.ini", ConfigPath, 0)
}
Cfg := LoadConfig()
Lang := PickLanguage(StrLower(Setting("Language", "auto")))
errs := Validate(Cfg)
if (errs.Length > 0) {
    msg := ""
    for e in errs
        msg .= "- " e "`n"
    if (A_Args.Length >= 1 && A_Args[1] = "--selftest") {
        FileAppend("CONFIG ERRORS:`n" msg, "**")
        ExitApp(1)
    }
    MsgBox(Format(Tr("Problems in profiles.ini:`n`n{1}", "Błędy w profiles.ini:`n`n{1}"), msg), "MacroPad", 0x10)
    ExitApp(1)
}

ProfileOrder := ListOf(Cfg["settings"], "Order")
InitIcons()

; command line modes (CI, scripts): an error is printed and exits with 1 instead of waiting in a dialog nobody can click
CliError(e, mode) {
    CliOut("ERROR: " e.Message " (line " e.Line ")`n")
    ExitApp(1)
}
if (A_Args.Length >= 1 && SubStr(A_Args[1], 1, 2) = "--")
    OnError(CliError)

if (A_Args.Length >= 1 && A_Args[1] = "--selftest") {
    CliOut("OK: " ProfileOrder.Length " profiles`n")
    ExitApp(0)
}
if (A_Args.Length >= 3 && A_Args[1] = "--resolve") {
    CliOut(SplitLabel(Lookup(A_Args[2], A_Args[3], A_Args.Length >= 4 ? A_Args[4] : "", A_Args.Length >= 5 ? A_Args[5] : ""))[1] "`n")
    ExitApp(0)
}
if (A_Args.Length >= 2 && A_Args[1] = "--check-profile") {
    ; --check-profile file : would importing this profile file leave a valid profiles.ini?
    text := FileRead(A_Args[2], "UTF-8")
    imp := ParseIni(text)
    src := StrSplit(text, "`n", "`r")
    lines := ReadLines()
    order := ListOf(Cfg["settings"], "Order")
    names := []
    for pname, v in imp {
        if (pname = "settings" || pname = "apps")
            continue
        names.Push(pname)
        SectionRange(src, pname, &ss, &se)
        if SectionRange(lines, pname, &s, &e)
            Loop e - s + 1
                lines.RemoveAt(s)
        lines.Push("")
        Loop se - ss + 1
            lines.Push(src[ss + A_Index - 1])
        if !HasValue(order, pname)
            order.Push(pname)
    }
    joined := ""
    for pname in order
        joined .= (joined = "" ? "" : ", ") pname
    IniSetLines(lines, "settings", "Order", joined)
    merged := ""
    for rawLine in lines
        merged .= rawLine "`n"
    cerrs := Validate(ParseIni(merged))
    if (names.Length = 0)
        cerrs.Push("no profile section found")
    for ce in cerrs
        CliOut("ERROR: " ce "`n")
    CliOut(cerrs.Length ? "" : "OK: " A_Args[2] " (" names.Length " profile)`n")
    ExitApp(cerrs.Length ? 1 : 0)
}
if (A_Args.Length >= 2 && A_Args[1] = "--test") {
    ; --test file : lines "Profile|Button|Mode|Exe|Expected" (# = comment); exit 1 on any mismatch
    total := 0
    bad := 0
    for tline in StrSplit(FileRead(A_Args[2], "UTF-8"), "`n", "`r") {
        tline := Trim(tline)
        if (tline = "" || SubStr(tline, 1, 1) = "#")
            continue
        p := StrSplit(tline, "|")
        total += 1
        if (p.Length < 5) {
            bad += 1
            CliOut("BAD LINE: " tline "`n")
            continue
        }
        pr := Trim(p[1])
        got := Cfg.Has(pr) ? SplitLabel(Lookup(pr, Trim(p[2]), Trim(p[3]), Trim(p[4])))[1] : "<no such profile>"
        want := Trim(p[5])
        if !(got == want) {
            bad += 1
            CliOut("FAIL " pr " " Trim(p[2]) " [" Trim(p[3]) "] " Trim(p[4]) ": got '" got "', want '" want "'`n")
        }
    }
    CliOut((bad ? "FAILED " bad " of " total : "OK: " total " mappings") "`n")
    ExitApp(bad ? 1 : 0)
}
if (A_Args.Length >= 4 && A_Args[1] = "--render") {
    ; --render Profile Mode Out.png [Btn]
    HudInit(false)
    Profile := A_Args[2]
    modes := ModeList(Profile)
    for i, m in modes
        if (m = A_Args[3])
            ModeIdx[Profile] := i
    HudBackdrop := Col(0xFF, 0x0D1117)
    HudScale := HudSize / 100
    PadPresent := 1
    HudFakeVol := 42
    KnobAng := 30.0
    KnobTarget := 30.0
    if (A_Args.Length >= 5 && A_Args[5] != "-")
    {
        FlashT[A_Args[5]] := A_TickCount + 60000   ; far future = full flash in the image
        LastLabel := LabelFor(A_Args[5])
        LastTick := A_TickCount + 60000
    }
    if (A_Args.Length >= 6)
        Theme := A_Args[6]
    HudRender()
    ExitApp(HudSavePng(A_Args[4]))
}

EnsureSingleInstance()
LongPressMs   := Integer(Setting("LongPressMs", "600"))
AutoSwitch    := SettingBool("AutoSwitch", false)
HudMode       := StrLower(Setting("Hud", SettingBool("Overlay", true) ? "auto" : "off"))
HudAutoHideMs := Integer(Setting("HudAutoHideMs", "2500"))
HudIdle       := Round(Integer(Setting("HudIdleOpacity", "55")) * 2.55)
Theme         := StrLower(Setting("Theme", "dark"))
SoundOn       := SettingBool("Sound", false)
HudFullscreen := SettingBool("HudInFullscreen", false)
DoubleMs      := Integer(Setting("DoubleTapMs", "300"))
HudSize       := Integer(Setting("HudSize", "85"))
RepeatDelay   := Integer(Setting("RepeatDelayMs", "400"))
RepeatMs      := Integer(Setting("RepeatMs", "80"))
AccentSource  := StrLower(Setting("AccentSource", "profile"))
HudCollapse   := (Setting("HudCollapse", "1") != "0")
AlbumArt      := (Setting("AlbumArt", "1") != "0")
if RegExMatch(Setting("PadId", ""), "^([0-9a-fA-F]{4}):([0-9a-fA-F]{4})$", &pm)
    PadVidPid := "VID_" StrUpper(pm[1]) "&PID_" StrUpper(pm[2])
Profile       := ProfileOrder[1]
LoadState()

for physKey, btn in PhysKeys {
    KeyUpCount[physKey] := 0
    Hotkey("$" physKey, OnPress.Bind(physKey, btn))
    Hotkey("$" physKey " up", OnRelease.Bind(physKey))
}
Hotkey("^!p", (*) => NextProfile())

OnExit(MediaKill)
BuildTray()
UpdateTray()
HudInit()
HudApplyMode()
if !FileExist(WelcomeMark)
    SetTimer(ShowWelcome, -1500)
PadCheck()
UpdateTray()
; the pad is re-checked when Windows reports a device change (and every 30 s as a safety net)
OnMessage(0x219, (*) => SetTimer(PadCheck, -600))
SetTimer(PadCheck, 30000)
ConfigStamp := FileGetTime(ConfigPath, "M")
SetTimer(WatchConfig, 2000)
SetTimer(AutoCheck, 300)
