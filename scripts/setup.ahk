#Requires AutoHotkey v2.0
#SingleInstance Force
; ============================================================
;  macropad-setup.exe: installs MacroPad for the current user (no admin rights).
;    macropad-setup.exe              window: install / update / uninstall
;    macropad-setup.exe /S           silent install (add /dir=PATH, /nostartup, /nomenu, /norun)
;    macropad-setup.exe /uninstall   remove (keeps profiles.ini; add /purge to delete it too; /S = silent)
;  Built by scripts\build.ps1 together with macropad.exe, which it carries inside.
; ============================================================
AppName  := "MacroPad"
RegKey   := "HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\MacroPad"
DefDir   := EnvGet("LOCALAPPDATA") "\Programs\MacroPad"
Silent   := false
Purge    := false
Uninst   := false
OptDir   := ""
OptStart := true
OptMenu  := true
OptRun   := true
for a in A_Args {
    switch StrLower(a) {
        case "/s", "/silent": Silent := true
        case "/uninstall": Uninst := true
        case "/purge": Purge := true
        case "/nostartup": OptStart := false
        case "/nomenu": OptMenu := false
        case "/norun": OptRun := false
        default:
            if (SubStr(a, 1, 5) = "/dir=")
                OptDir := Trim(SubStr(a, 6), '"')
    }
}
Installed := RegRead(RegKey, "InstallLocation", "")
InstDir := OptDir != "" ? OptDir : (Installed != "" ? Installed : DefDir)
Ver := "dev"   ;@VERSION

StartupLnk() => A_Startup "\MacroPad.lnk"
MenuLnk() => A_Programs "\MacroPad.lnk"

if Uninst {
    if (!Silent && MsgBox("Remove MacroPad from this computer?`n(Your profiles.ini stays unless you use /purge.)", AppName, 0x24) != "Yes")
        ExitApp()
    DoUninstall()
    if !Silent
        MsgBox("MacroPad was removed.", AppName, 0x40)
    ExitApp()
}
if Silent {
    DoInstall()
    ExitApp()
}

g := Gui("+AlwaysOnTop", "MacroPad setup")
g.BackColor := "11151B"
g.SetFont("s16 cFFFFFF", "Segoe UI Semibold")
g.AddText("w420", Installed != "" ? "Update MacroPad" : "Install MacroPad")
g.SetFont("s10 cB8C0CC", "Segoe UI")
g.AddText("w420 y+4", "Profiles, layers and an on-screen HUD for the 3-key + knob pad. Installed for your user only, no admin rights.")
g.SetFont("s10 cE6EDF3", "Segoe UI")
g.AddText("y+16", "Folder")
eDir := g.AddEdit("w330 x+8 yp-3", InstDir)
bBrowse := g.AddButton("x+6 yp-1 w70", "Browse")
cStart := g.AddCheckbox("xm y+16 Checked", "Start with Windows")
cMenu := g.AddCheckbox("xm y+8 Checked", "Add a Start menu shortcut")
cRun := g.AddCheckbox("xm y+8 Checked", "Run MacroPad when finished")
bOk := g.AddButton("xm y+22 w130 Default", Installed != "" ? "Update" : "Install")
bUn := g.AddButton("x+8 w130", "Uninstall")
bUn.Enabled := (Installed != "")
bCancel := g.AddButton("x+8 w100", "Close")
bBrowse.OnEvent("Click", (*) => (d := DirSelect("*" eDir.Value, 3, "Install folder"), d != "" ? eDir.Value := d "\MacroPad" : 0))
bOk.OnEvent("Click", Go)
bUn.OnEvent("Click", (*) => (g.Destroy(), RunUninstallFromWindow()))
bCancel.OnEvent("Click", (*) => ExitApp())
g.OnEvent("Close", (*) => ExitApp())
try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
for c in [bBrowse, bOk, bUn, bCancel]
    try DllCall("uxtheme\SetWindowTheme", "Ptr", c.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
try DllCall("uxtheme\SetWindowTheme", "Ptr", eDir.Hwnd, "Str", "DarkMode_CFD", "Ptr", 0)
eDir.Opt("Background1B2028 cE6EDF3")
g.Show()
return

Go(*) {
    global InstDir, OptStart, OptMenu, OptRun
    InstDir := RTrim(Trim(eDir.Value), "\")
    OptStart := cStart.Value
    OptMenu := cMenu.Value
    OptRun := cRun.Value
    g.Destroy()
    if DoInstall()
        MsgBox("MacroPad is installed in`n" InstDir "`n`nIts icon is in the notification area (tray).", AppName, 0x40)
    ExitApp()
}

RunUninstallFromWindow() {
    if (MsgBox("Remove MacroPad from this computer?`n(Your profiles.ini stays.)", AppName, 0x24) = "Yes") {
        DoUninstall()
        MsgBox("MacroPad was removed.", AppName, 0x40)
    }
    ExitApp()
}

StopRunning(dir) {
    DetectHiddenWindows True
    target := dir "\macropad.exe"
    for hwnd in WinGetList("ahk_exe macropad.exe") {
        try {
            if (StrLower(WinGetProcessPath(hwnd)) = StrLower(target))
                PostMessage(0x111, 65405, 0, , "ahk_id " hwnd)      ; ID_FILE_EXIT
        }
    }
    Loop 20 {                                                           ; up to 2 s, then force
        if !AnyRunning(target)
            return
        Sleep(100)
    }
    for pid in PidsOf(target)
        try ProcessClose(pid)
    Sleep(300)
}

AnyRunning(target) => PidsOf(target).Length > 0

PidsOf(target) {
    out := []
    for proc in ComObjGet("winmgmts:").ExecQuery("Select ProcessId,ExecutablePath from Win32_Process where Name='macropad.exe'")
        if (proc.ExecutablePath != "" && StrLower(proc.ExecutablePath) = StrLower(target))
            out.Push(proc.ProcessId)
    return out
}

MakeLink(lnk, target, dir) {
    FileCreateShortcut(target, lnk, dir, "", "MacroPad profiles")
}

DoInstall() {
    exe := InstDir "\macropad.exe"
    try {
        DirCreate(InstDir)
        StopRunning(InstDir)
        FileInstall("..\dist\macropad.exe", exe, 1)
        if !FileExist(InstDir "\profiles.ini")                  ; never overwrite the user's profiles
            FileInstall("..\profiles.ini", InstDir "\profiles.ini", 0)
        if A_IsCompiled
            FileCopy(A_ScriptFullPath, InstDir "\macropad-setup.exe", 1)
    } catch as e {
        if !Silent
            MsgBox("Could not install:`n" e.Message, AppName, 0x10)
        return false
    }
    if OptStart
        MakeLink(StartupLnk(), exe, InstDir)
    else if FileExist(StartupLnk())
        FileDelete(StartupLnk())
    if OptMenu
        MakeLink(MenuLnk(), exe, InstDir)
    RegWrite(AppName, "REG_SZ", RegKey, "DisplayName")
    RegWrite(Ver, "REG_SZ", RegKey, "DisplayVersion")
    RegWrite("pi0trdotsys", "REG_SZ", RegKey, "Publisher")
    RegWrite(InstDir, "REG_SZ", RegKey, "InstallLocation")
    RegWrite(exe, "REG_SZ", RegKey, "DisplayIcon")
    RegWrite("https://github.com/pi0trdotsys/macropad-profiles", "REG_SZ", RegKey, "URLInfo")
    RegWrite('"' InstDir '\macropad-setup.exe" /uninstall', "REG_SZ", RegKey, "UninstallString")
    RegWrite(1, "REG_DWORD", RegKey, "NoModify")
    RegWrite(1, "REG_DWORD", RegKey, "NoRepair")
    if OptRun
        Run('"' exe '"', InstDir)
    return true
}

DoUninstall() {
    dir := RegRead(RegKey, "InstallLocation", "")
    if (dir = "")
        dir := InstDir
    StopRunning(dir)
    for f in [StartupLnk(), MenuLnk()]
        if FileExist(f)
            try FileDelete(f)
    try FileDelete(dir "\macropad.exe")
    if Purge {
        for f in ["profiles.ini", "state.txt", "welcome.done"]
            try FileDelete(dir "\" f)
    }
    ; the running setup cannot delete itself: a detached command removes it, then the folder if nothing else is left
    self := dir "\macropad-setup.exe"
    cmd := A_ComSpec ' /c ping -n 3 127.0.0.1 >nul & del /f /q "' self '" & rmdir "' dir '" 2>nul'
    try Run(cmd, , "Hide")
    try RegDeleteKey(RegKey)
}
