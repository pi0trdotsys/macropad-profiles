#Requires AutoHotkey v2.0
; Not "Force": --selftest / --resolve / --render must not kill a running daemon.
; The daemon replaces older copies of itself explicitly (ReplaceOtherInstances).
#SingleInstance Off
Persistent

; ============================================================
;  macropad-profiles
;  Pad (see ch57x-config.yaml) sends plain F13-F18:
;    F13 K1   F14 K2   F15 K3   F16 knob left   F17 knob right   F18 knob press
;  This daemon maps them to actions defined in profiles.ini and shows a HUD.
;
;  Command line (used by CI and for debugging):
;    --selftest                          validate profiles.ini, exit 0/1
;    --resolve Profile Btn [Mode] [Exe]  print the action a button resolves to
;    --render Profile Mode Out.png [Btn] render the HUD to a PNG (Mode "-" = none)
; ============================================================

ConfigPath := A_ScriptDir "\profiles.ini"
StatePath  := A_ScriptDir "\state.txt"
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
FmtCache      := Map()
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

; ---------------- VALIDATION ----------------
Validate(c) {
    errs := []
    if (c.Count = 0) {
        errs.Push("profiles.ini not found or empty: " ConfigPath)
        return errs
    }
    order := c.Has("settings") ? ListOf(c["settings"], "Order") : []
    if (order.Length = 0)
        errs.Push("[settings] Order is missing or empty")
    if (c.Has("settings") && c["settings"].Has("Hud")
        && !HasValue(["auto", "pinned", "off"], c["settings"]["Hud"]))
        errs.Push("[settings] Hud must be auto, pinned or off")

    for name in order {
        if !c.Has(name) {
            errs.Push("Profile '" name "' is listed in Order but has no [" name "] section")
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
                    errs.Push("[" name "] Accent must look like #58a6ff")
                continue
            }
            parts := SplitKey(key)
            if !HasValue(Buttons, parts[1]) {
                errs.Push("[" name "] unknown button in '" key "' (use K1 K2 K3 L R C)")
                continue
            }
            if (parts[2] != "" && !HasValue(modes, parts[2]))
                errs.Push("[" name "] '" key "' uses mode '" parts[2] "' that is not listed in Modes")
            act := SplitLabel(val)[1]
            if (SubStr(act, 1, 1) = "@" && !HasValue(Builtins, SubStr(act, 2)))
                errs.Push("[" name "] '" key "' uses unknown built-in '" act "'")
            actions += 1
        }
        if (actions = 0)
            errs.Push("[" name "] has no actions")
        if (sec.Has("CommandMode")) {
            if !HasValue(modes, sec["CommandMode"])
                errs.Push("[" name "] CommandMode '" sec["CommandMode"] "' is not listed in Modes")
            if (ListOf(sec, "Commands").Length = 0)
                errs.Push("[" name "] CommandMode is set but Commands is empty")
        }
    }

    if c.Has("apps") {
        for exe, prof in c["apps"]
            if !HasValue(order, prof)
                errs.Push("[apps] " exe " points to unknown profile '" prof "'")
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

AccentOf(profile) {
    sec := Cfg[profile]
    if (sec.Has("Accent") && RegExMatch(sec["Accent"], "i)^#?([0-9a-f]{6})$", &m))
        return Integer("0x" m[1])
    idx := 1
    for i, n in ProfileOrder
        if (n = profile)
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
    try
        return WinGetProcessName("A")
    catch
        return ""
}

; Most specific wins: BTN.mode@exe > BTN@exe > BTN.mode > BTN
Lookup(profile, btn, mode, exe) {
    sec := Cfg[profile]
    cands := []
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
    names := Map("Media_Prev", "Prev", "Media_Play_Pause", "Play / Pause", "Media_Next", "Next",
                 "Volume_Down", "Vol −", "Volume_Up", "Vol +", "Volume_Mute", "Mute",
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
        return "Mode"
    if (action = "@next-profile")
        return "Next profile"
    if (action = "@cmd-send")
        return "Send cmd"
    if (action = "@cmd-next" || action = "@cmd-prev")
        return "Cmd"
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

LabelFor(btn) {
    parts := SplitLabel(Lookup(Profile, btn, CurrentMode(Profile), ActiveExe()))
    lbl := (parts[2] != "") ? parts[2] : AutoLabel(parts[1])
    return StrReplace(lbl, "{cmd}", CurrentCommand())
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

Press(btn) {
    action := Lookup(Profile, btn, CurrentMode(Profile), ActiveExe())
    if Debug
        Toast(btn " → " SplitLabel(action)[1])
    HudFlash(btn)
    Execute(action)
}

; A hotkey key is blocked from the system, so GetKeyState / KeyWait report it as
; already released. The release is tracked explicitly through "<key> up" hotkeys.
OnRelease(physKey, *) {
    KeyUpCount[physKey] += 1
}

OnPress(physKey, btn, *) {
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
                HudProgress(0)
                NextProfile()
                while (KeyUpCount[physKey] = upAtStart && A_TickCount - start < 5000)
                    Sleep(25)
                return
            }
            HudProgress(t / LongPressMs)
            Sleep(25)
        }
        HudProgress(0)
    }
    Press(btn)
}

; ---------------- PROFILES ----------------
SetProfile(name) {
    global Profile
    Profile := name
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
    global LastExe
    if (!AutoSwitch || !Cfg.Has("apps"))
        return
    exe := ActiveExe()
    if (exe = "" || exe = LastExe)
        return
    LastExe := exe
    if (Cfg["apps"].Has(exe) && Profile != Cfg["apps"][exe])
        SetProfile(Cfg["apps"][exe])
}

; ---------------- STATE ----------------
SaveState() {
    try FileDelete(StatePath)
    try FileAppend(Profile "`n" (AutoSwitch ? "1" : "0") "`n" HudMode "`n", StatePath, "UTF-8-RAW")
}

LoadState() {
    global Profile, AutoSwitch, HudMode
    if !FileExist(StatePath)
        return
    lines := StrSplit(FileRead(StatePath, "UTF-8"), "`n", "`r")
    if (lines.Length >= 1 && HasValue(ProfileOrder, lines[1]))
        Profile := lines[1]
    if (lines.Length >= 2 && lines[2] != "")
        AutoSwitch := (lines[2] = "1")
    if (lines.Length >= 3 && HasValue(["auto", "pinned", "off"], lines[3]))
        HudMode := lines[3]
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
        HudScale := A_ScreenDPI / 96
        HudGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80000 +E0x20 +E0x08000000")
        HudGui.Show("NA x-32000 y-32000 w1 h1")
        HudHwnd := HudGui.Hwnd
    }
}

HudFreeSurface() {
    global HudHdc, HudBmp, HudOldBmp, HudG, HudBits
    if HudG
        DllCall("gdiplus\GdipDeleteGraphics", "Ptr", HudG)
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
    DllCall("gdiplus\GdipCreateFromHDC", "Ptr", hdc, "Ptr*", &g)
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

GFmt(align, valign) {
    key := align "|" valign
    if FmtCache.Has(key)
        return FmtCache[key]
    fmt := 0
    DllCall("gdiplus\GdipCreateStringFormat", "Int", 0, "Int", 0, "Ptr*", &fmt)
    DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", fmt, "Int", align)
    DllCall("gdiplus\GdipSetStringFormatLineAlign", "Ptr", fmt, "Int", valign)
    DllCall("gdiplus\GdipSetStringFormatTrimming", "Ptr", fmt, "Int", 3)
    FmtCache[key] := fmt
    return fmt
}

; align: 0 left 1 center 2 right   valign: 0 top 1 middle 2 bottom   style: 0 regular 1 bold
GText(text, x, y, w, h, px, argb, style := 0, align := 0, valign := 1, fam := "Segoe UI") {
    rc := Buffer(16)
    NumPut("Float", x, rc, 0)
    NumPut("Float", y, rc, 4)
    NumPut("Float", w, rc, 8)
    NumPut("Float", h, rc, 12)
    br := GBrush(argb)
    DllCall("gdiplus\GdipDrawString", "Ptr", HudG, "WStr", text, "Int", -1, "Ptr", GFont(fam, px, style), "Ptr", rc, "Ptr", GFmt(align, valign), "Ptr", br)
    DllCall("gdiplus\GdipDeleteBrush", "Ptr", br)
}

TextW(text, px, style := 0, fam := "Segoe UI") {
    rc := Buffer(16, 0)
    out := Buffer(16, 0)
    NumPut("Float", 4000, rc, 8)
    NumPut("Float", 100, rc, 12)
    cp := 0
    ln := 0
    DllCall("gdiplus\GdipMeasureString", "Ptr", HudG, "WStr", text, "Int", -1, "Ptr", GFont(fam, px, style), "Ptr", rc, "Ptr", GFmt(0, 1), "Ptr", out, "Int*", &cp, "Int*", &ln)
    return NumGet(out, 8, "Float")
}

; ---- animation helpers ----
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
    s := HudScale
    M := 16 * s
    W := 460 * s
    H := 196 * s
    HudEnsureSurface(Ceil(W + 2 * M), Ceil(H + 2 * M))
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", HudG, "UInt", HudBackdrop)

    accent := AccentOf(Profile)
    mode := CurrentMode(Profile)
    white := 0xFFFFFF
    ink := 0xE6EDF3
    muted := 0x8B949E

    ; shadow
    Loop 8 {
        grow := (9 - A_Index) * 1.6 * s
        FillRound(Col(9, 0), M - grow, M - grow + 5 * s, W + 2 * grow, H + 2 * grow, 18 * s + grow)
    }
    ; panel
    FillRound(Col(0xF2, 0x11151B), M, M, W, H, 18 * s)
    StrokeRound(Col(0x2A, white), 1.2 * s, M + 0.6 * s, M + 0.6 * s, W - 1.2 * s, H - 1.2 * s, 18 * s)

    ; header: accent dot with glow, profile name, mode chip, command chip
    dx := M + 28 * s
    dy := M + 36 * s
    FillCircle(Col(0x22, accent), dx, dy, 11 * s)
    FillCircle(Col(0x44, accent), dx, dy, 8.5 * s)
    FillCircle(Col(0xFF, accent), dx, dy, 5.5 * s)
    GText(Profile, M + 46 * s, M + 22 * s, 230 * s, 28 * s, 18 * s, Col(0xFF, ink), 0, 0, 1, "Segoe UI Semibold")

    chipRight := M + W - 22 * s
    if (mode != "") {
        txt := StrUpper(mode)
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
        GText(cmd, cx, M + 25 * s, cw, 22 * s, 12 * s, Col(0xFF, ink), 0, 1, 1, "Consolas")
    }

    ; body: three keycaps
    yb := M + 64 * s
    Loop 3 {
        btn := "K" A_Index
        kx := M + 22 * s + (A_Index - 1) * 88 * s
        f := FlashAmt(btn)
        if (f > 0) {
            Loop 3
                FillRound(Col(Round(f * 22), accent), kx - A_Index * 2.5 * s, yb - A_Index * 2.5 * s, 78 * s + A_Index * 5 * s, 68 * s + A_Index * 5 * s, 12 * s + A_Index * 2.5 * s)
        }
        FillRound(Col(0xFF, Lerp(0x1B2028, accent, f * 0.9)), kx, yb, 78 * s, 68 * s, 12 * s)
        StrokeRound(Col(0x30, Lerp(white, accent, f)), 1.1 * s, kx, yb, 78 * s, 68 * s, 12 * s)
        GText(A_Index, kx + 9 * s, yb + 5 * s, 16 * s, 14 * s, 10 * s, Col(0xB0, Lerp(muted, white, f)), 0, 0, 1)
        GText(LabelFor(btn), kx + 4 * s, yb + 17 * s, 70 * s, 46 * s, 12.5 * s, Col(0xFF, Lerp(ink, 0x0B0F14, f * 0.85)), 0, 1, 1)
    }

    ; knob: mode ring, body, pointer, press label, long-press progress
    kcx := M + 369 * s
    kcy := yb + 34 * s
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
    FillCircle(Col(0xFF, Lerp(0x1B2028, accent, fc * 0.9)), kcx, kcy, 27 * s)
    StrokeCircle(Col(0x34, Lerp(white, accent, fc)), 1.2 * s, kcx, kcy, 27 * s)
    rad := (-90 + KnobAng) * 0.0174533
    FillCircle(Col(0xFF, Lerp(accent, white, 0.25)), kcx + 20 * s * Cos(rad), kcy + 20 * s * Sin(rad), 3 * s)
    GText(LabelFor("C"), kcx - 21 * s, kcy - 9 * s, 42 * s, 18 * s, 10.5 * s, Col(0xFF, Lerp(ink, 0x0B0F14, fc * 0.85)), 0, 1, 1)
    if (LongProg > 0)
        StrokeArc(Col(0xFF, white), 3.2 * s, kcx, kcy, 43 * s, -90, LongProg * 360)

    ; row under the pad: volume bar (or a hint) on the left, knob direction labels on the right
    rowY := yb + 78 * s
    if HasVolume() {
        vol := CurrentVol()
        muted_ := CurrentMute()
        bx := M + 22 * s
        bw := 196 * s
        FillRound(Col(0x26, white), bx, rowY + 5 * s, bw, 6 * s, 3 * s)
        if (vol > 0)
            FillRound(Col(0xFF, muted_ ? 0x57606A : accent), bx, rowY + 5 * s, Max(6 * s, bw * vol / 100), 6 * s, 3 * s)
        GText(muted_ ? "MUTED" : vol "%", bx + bw + 8 * s, rowY, 60 * s, 16 * s, 11 * s, Col(0xFF, muted_ ? muted : ink), 1, 0, 1)
    } else {
        GText("hold the knob for the next profile", M + 22 * s, rowY, 240 * s, 16 * s, 10.5 * s, Col(0xB0, muted), 0, 0, 1)
    }
    fl := FlashAmt("L")
    fr := FlashAmt("R")
    GText("‹ " LabelFor("L"), M + 282 * s, rowY, 80 * s, 16 * s, 11 * s, Col(0xFF, Lerp(muted, accent, fl)), 0, 2, 1)
    GText(LabelFor("R") " ›", M + 376 * s, rowY, 80 * s, 16 * s, 11 * s, Col(0xFF, Lerp(muted, accent, fr)), 0, 0, 1)

    ; profile dots, the active one stretches into a pill
    n := ProfileOrder.Length
    dd := 7 * s
    gp := 8 * s
    aw := 24 * s
    total := (n - 1) * dd + aw + (n - 1) * gp
    px := M + W / 2 - total / 2
    py := M + 172 * s
    for i, nm in ProfileOrder {
        ac := AccentOf(nm)
        if (nm = Profile) {
            FillRound(Col(0xFF, ac), px, py - dd / 2, aw, dd, dd / 2)
            px += aw + gp
        } else {
            FillRound(Col(0x70, ac), px, py - dd / 2, dd, dd, dd / 2)
            px += dd + gp
        }
    }
}

HudPresent() {
    if !HudHwnd
        return
    s := HudScale
    MonitorGetWorkArea(MonitorGetPrimary(), &l, &t, &r, &b)
    pos := StrLower(Setting("OverlayPos", "bottom-right"))
    x := InStr(pos, "left") ? l + Round(8 * s) : r - HudSW - Round(8 * s)
    y := InStr(pos, "top") ? t + Round(8 * s) : b - HudSH - Round(8 * s)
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
    DllCall("UpdateLayeredWindow", "Ptr", HudHwnd, "Ptr", 0, "Ptr", pt, "Ptr", sz, "Ptr", HudHdc, "Ptr", src, "UInt", 0, "Ptr", bf, "UInt", 2)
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

; ---- HUD behaviour: show, fade, idle, flash ----
HudShow() {
    global HudTarget
    if (HudMode = "off")
        return
    HudTarget := 255
    SetTimer(HudIdleFn, -HudAutoHideMs)
    SetTimer(HudTick, 15)
    SetTimer(HudPoll, 150)
}

HudIdleFn() {
    global HudTarget
    HudTarget := (HudMode = "pinned") ? HudIdle : 0
    SetTimer(HudTick, 15)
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
    global KnobTarget
    if (HudMode = "off")
        return
    FlashT[btn] := A_TickCount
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
    global HudAlpha, KnobAng
    busy := false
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
        if (A_TickCount - t < 270)
            busy := true
    if (LongProg > 0)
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
    if !HasVolume()
        return
    now := CurrentVol() "|" CurrentMute()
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
    for n in ProfileOrder
        A_TrayMenu.Uncheck(n)
    A_TrayMenu.Check(Profile)
    SetCheck(A_TrayMenu, "Auto-switch by app", AutoSwitch)
    SetCheck(A_TrayMenu, "Button preview (debug)", Debug)
    SetCheck(HudMenu, "Auto-hide", HudMode = "auto")
    SetCheck(HudMenu, "Always visible", HudMode = "pinned")
    SetCheck(HudMenu, "Off", HudMode = "off")
    A_IconTip := "MacroPad: " Profile
}

BuildTray() {
    global HudMenu
    A_TrayMenu.Delete()
    for n in ProfileOrder
        A_TrayMenu.Add(n, ((name, *) => SetProfile(name)).Bind(n))
    A_TrayMenu.Add()
    HudMenu := Menu()
    HudMenu.Add("Auto-hide", (*) => SetHudMode("auto"))
    HudMenu.Add("Always visible", (*) => SetHudMode("pinned"))
    HudMenu.Add("Off", (*) => SetHudMode("off"))
    A_TrayMenu.Add("HUD", HudMenu)
    A_TrayMenu.Add("Auto-switch by app", ToggleAuto)
    A_TrayMenu.Add("Button preview (debug)", ToggleDebug)
    A_TrayMenu.Add()
    A_TrayMenu.Add("Edit profiles.ini", (*) => Run('notepad.exe "' ConfigPath '"'))
    A_TrayMenu.Add("Reload", (*) => Reload())
    A_TrayMenu.Add("Exit", (*) => ExitApp())
}

; ---------------- ONE DAEMON AT A TIME ----------------
ReplaceOtherInstances() {
    DetectHiddenWindows True
    SetTitleMatchMode 2
    me := ProcessExist()
    for hwnd in WinGetList(A_ScriptFullPath " ahk_class AutoHotkey") {
        if (WinGetPID(hwnd) = me)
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
Cfg := LoadConfig()
errs := Validate(Cfg)
if (errs.Length > 0) {
    msg := ""
    for e in errs
        msg .= "- " e "`n"
    if (A_Args.Length >= 1 && A_Args[1] = "--selftest") {
        FileAppend("CONFIG ERRORS:`n" msg, "**")
        ExitApp(1)
    }
    MsgBox("Problems in profiles.ini:`n`n" msg, "MacroPad", 0x10)
    ExitApp(1)
}

ProfileOrder := ListOf(Cfg["settings"], "Order")

if (A_Args.Length >= 1 && A_Args[1] = "--selftest") {
    FileAppend("OK: " ProfileOrder.Length " profiles`n", "*")
    ExitApp(0)
}
if (A_Args.Length >= 3 && A_Args[1] = "--resolve") {
    FileAppend(SplitLabel(Lookup(A_Args[2], A_Args[3], A_Args.Length >= 4 ? A_Args[4] : "", A_Args.Length >= 5 ? A_Args[5] : ""))[1] "`n", "*")
    ExitApp(0)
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
    HudFakeVol := 42
    KnobAng := 30.0
    KnobTarget := 30.0
    if (A_Args.Length >= 5)
        FlashT[A_Args[5]] := A_TickCount + 60000   ; far future = full flash in the image
    HudRender()
    ExitApp(HudSavePng(A_Args[4]))
}

ReplaceOtherInstances()

LongPressMs   := Integer(Setting("LongPressMs", "600"))
AutoSwitch    := SettingBool("AutoSwitch", false)
HudMode       := StrLower(Setting("Hud", SettingBool("Overlay", true) ? "auto" : "off"))
HudAutoHideMs := Integer(Setting("HudAutoHideMs", "2500"))
HudIdle       := Round(Integer(Setting("HudIdleOpacity", "55")) * 2.55)
Profile       := ProfileOrder[1]
LoadState()

for physKey, btn in PhysKeys {
    KeyUpCount[physKey] := 0
    Hotkey("$" physKey, OnPress.Bind(physKey, btn))
    Hotkey("$" physKey " up", OnRelease.Bind(physKey))
}
Hotkey("^!p", (*) => NextProfile())

BuildTray()
UpdateTray()
HudInit()
HudApplyMode()
ConfigStamp := FileGetTime(ConfigPath, "M")
SetTimer(WatchConfig, 2000)
SetTimer(AutoCheck, 300)
