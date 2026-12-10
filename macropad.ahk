#Requires AutoHotkey v2.0
; Not "Force": --selftest / --resolve must not kill a running daemon.
; The daemon replaces older copies of itself explicitly (ReplaceOtherInstances).
#SingleInstance Off
Persistent

; ============================================================
;  macropad-profiles
;  Pad (see ch57x-config.yaml) sends plain F13-F18:
;    F13 K1   F14 K2   F15 K3   F16 knob left   F17 knob right   F18 knob press
;  This daemon maps them to actions defined in profiles.ini.
;
;  Command line (used by CI and for debugging):
;    --selftest                          validate profiles.ini, exit 0/1
;    --resolve Profile Btn [Mode] [Exe]  print the action a button resolves to
; ============================================================

ConfigPath := A_ScriptDir "\profiles.ini"
StatePath  := A_ScriptDir "\state.txt"
Buttons    := ["K1", "K2", "K3", "L", "R", "C"]
Builtins   := ["cycle-mode", "next-profile", "cmd-next", "cmd-prev", "cmd-send"]
PhysKeys   := Map("F13", "K1", "F14", "K2", "F15", "K3",
                  "F16", "L",  "F17", "R",  "F18", "C")

Cfg          := Map()
ProfileOrder := []
Profile      := ""
AutoSwitch   := false
OverlayOn    := true
Debug        := false
LongPressMs  := 600
ModeIdx      := Map()
CmdIdx       := Map()
LastExe      := ""
ToastGui     := ""
OverlayGui   := ""
OverlayText  := ""
ConfigStamp  := ""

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
            parts := SplitKey(key)
            if !HasValue(Buttons, parts[1]) {
                errs.Push("[" name "] unknown button in '" key "' (use K1 K2 K3 L R C)")
                continue
            }
            if (parts[2] != "" && !HasValue(modes, parts[2]))
                errs.Push("[" name "] '" key "' uses mode '" parts[2] "' that is not listed in Modes")
            if (SubStr(val, 1, 1) = "@" && !HasValue(Builtins, SubStr(val, 2)))
                errs.Push("[" name "] '" key "' uses unknown built-in '" val "'")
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
    Toast(Profile ": " CurrentMode(Profile))
    UpdateOverlay()
}

StepCommand(dir) {
    cmds := ListOf(Cfg[Profile], "Commands")
    if (cmds.Length = 0)
        return
    cur := CmdIdx.Has(Profile) ? CmdIdx[Profile] : 1
    CmdIdx[Profile] := Mod(cur - 1 + dir + cmds.Length, cmds.Length) + 1
    UpdateOverlay()
}

SendCommand() {
    cmds := ListOf(Cfg[Profile], "Commands")
    if (cmds.Length = 0)
        return
    cmd := cmds[CmdIdx.Has(Profile) ? CmdIdx[Profile] : 1]
    SendText(cmd)
    Send("{Enter}")
}

StatusText() {
    t := Profile
    mode := CurrentMode(Profile)
    if (mode != "")
        t .= " · " mode
    sec := Cfg[Profile]
    if (sec.Has("CommandMode") && sec["CommandMode"] = mode) {
        cmds := ListOf(sec, "Commands")
        if (cmds.Length > 0)
            t .= " · " cmds[CmdIdx.Has(Profile) ? CmdIdx[Profile] : 1]
    }
    return t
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

Builtin(name) {
    switch name {
        case "cycle-mode":   CycleMode()
        case "next-profile": NextProfile()
        case "cmd-next":     StepCommand(1)
        case "cmd-prev":     StepCommand(-1)
        case "cmd-send":     SendCommand()
    }
}

Execute(action) {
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
        Toast(btn " → " action)
    Execute(action)
}

OnPress(physKey, btn, *) {
    if (btn = "C") {
        ; KeyWait returns 0 when the key is still down after the timeout
        if !KeyWait(physKey, "T" (LongPressMs / 1000)) {
            NextProfile()
            KeyWait(physKey)
            return
        }
    }
    Press(btn)
}

; ---------------- PROFILES ----------------
SetProfile(name) {
    global Profile
    Profile := name
    SaveState()
    Toast("Profil: " name)
    UpdateOverlay()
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
    try FileAppend(Profile "`n" (AutoSwitch ? "1" : "0") "`n" (OverlayOn ? "1" : "0") "`n", StatePath, "UTF-8-RAW")
}

LoadState() {
    global Profile, AutoSwitch, OverlayOn
    if !FileExist(StatePath)
        return
    lines := StrSplit(FileRead(StatePath, "UTF-8"), "`n", "`r")
    if (lines.Length >= 1 && HasValue(ProfileOrder, lines[1]))
        Profile := lines[1]
    if (lines.Length >= 2 && lines[2] != "")
        AutoSwitch := (lines[2] = "1")
    if (lines.Length >= 3 && lines[3] != "")
        OverlayOn := (lines[3] = "1")
}

; ---------------- TOAST AND OVERLAY ----------------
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
    SetTimer(ToastHide, -1100)
}

ToastHide() {
    global ToastGui
    if IsObject(ToastGui) {
        ToastGui.Destroy()
        ToastGui := ""
    }
}

BuildOverlay() {
    global OverlayGui, OverlayText
    OverlayGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000 +E0x20")
    OverlayGui.BackColor := "161b22"
    OverlayGui.MarginX := 12
    OverlayGui.MarginY := 6
    OverlayGui.SetFont("s10 c58a6ff", "Consolas")
    OverlayText := OverlayGui.AddText("w300 Center", "")
}

UpdateOverlay() {
    if !OverlayOn {
        OverlayGui.Hide()
        return
    }
    OverlayText.Value := StatusText()
    OverlayGui.Show("NoActivate AutoSize")
    OverlayGui.GetPos(, , &w, &h)
    MonitorGetWorkArea(MonitorGetPrimary(), &l, &t, &r, &b)
    pos := StrLower(Setting("OverlayPos", "bottom-right"))
    x := InStr(pos, "left") ? l + 16 : r - w - 16
    y := InStr(pos, "top") ? t + 16 : b - h - 16
    OverlayGui.Move(x, y)
    WinSetTransparent(215, OverlayGui)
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

ToggleOverlay(*) {
    global OverlayOn
    OverlayOn := !OverlayOn
    SaveState()
    UpdateOverlay()
    UpdateTray()
}

SetCheck(item, on) {
    if on
        A_TrayMenu.Check(item)
    else
        A_TrayMenu.Uncheck(item)
}

UpdateTray() {
    for n in ProfileOrder
        A_TrayMenu.Uncheck(n)
    A_TrayMenu.Check(Profile)
    SetCheck("Auto-switch by app", AutoSwitch)
    SetCheck("Status overlay", OverlayOn)
    SetCheck("Button preview (debug)", Debug)
    A_IconTip := "MacroPad: " StatusText()
}

BuildTray() {
    A_TrayMenu.Delete()
    for n in ProfileOrder
        A_TrayMenu.Add(n, ((name, *) => SetProfile(name)).Bind(n))
    A_TrayMenu.Add()
    A_TrayMenu.Add("Auto-switch by app", ToggleAuto)
    A_TrayMenu.Add("Status overlay", ToggleOverlay)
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
    FileAppend(Lookup(A_Args[2], A_Args[3], A_Args.Length >= 4 ? A_Args[4] : "", A_Args.Length >= 5 ? A_Args[5] : "") "`n", "*")
    ExitApp(0)
}

ReplaceOtherInstances()

LongPressMs := Integer(Setting("LongPressMs", "600"))
AutoSwitch  := SettingBool("AutoSwitch", false)
OverlayOn   := SettingBool("Overlay", true)
Profile     := ProfileOrder[1]
LoadState()

for physKey, btn in PhysKeys
    Hotkey("$" physKey, OnPress.Bind(physKey, btn))
Hotkey("^!p", (*) => NextProfile())

BuildTray()
BuildOverlay()
UpdateTray()
UpdateOverlay()
ConfigStamp := FileGetTime(ConfigPath, "M")
SetTimer(WatchConfig, 2000)
SetTimer(AutoCheck, 300)
Toast("MacroPad: " Profile)
