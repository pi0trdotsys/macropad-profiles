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
Lang     := (DllCall("GetUserDefaultUILanguage", "UShort") & 0x3FF) = 0x15 ? "pl" : "en"
Tr(en, pl) => Lang = "pl" ? pl : en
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
    if (!Silent && MsgBox(Tr("Remove MacroPad from this computer?`n(Your profiles.ini stays unless you use /purge.)", "Usunąć MacroPad z tego komputera?`n(Twój plik profiles.ini zostanie, chyba że użyjesz /purge.)"), AppName, 0x24) != "Yes")
        ExitApp()
    DoUninstall()
    if !Silent
        MsgBox(Tr("MacroPad was removed.", "MacroPad został usunięty."), AppName, 0x40)
    ExitApp()
}
if Silent {
    DoInstall()
    ExitApp()
}

g := Gui("+AlwaysOnTop", Tr("MacroPad setup", "Instalator MacroPad"))
g.BackColor := "11151B"
g.SetFont("s16 cFFFFFF", "Segoe UI Semibold")
g.AddText("w420", Installed != "" ? Tr("Update MacroPad", "Aktualizacja MacroPad") : Tr("Install MacroPad", "Instalacja MacroPad"))
g.SetFont("s10 cB8C0CC", "Segoe UI")
g.AddText("w420 y+4", Tr("Profiles, layers and an on-screen HUD for the 3-key + knob pad. Installed for your user only, no admin rights.", "Profile, warstwy i panel na ekranie dla pada z 3 klawiszami i pokrętłem. Instalacja tylko dla Ciebie, bez praw administratora."))
g.SetFont("s10 cE6EDF3", "Segoe UI")
g.AddText("y+16", Tr("Folder", "Folder"))
eDir := g.AddEdit("w330 x+8 yp-3", InstDir)
bBrowse := g.AddButton("x+6 yp-1 w70", Tr("Browse", "Wybierz"))
cStart := g.AddCheckbox("xm y+16 Checked", Tr("Start with Windows", "Uruchamiaj z Windows"))
cMenu := g.AddCheckbox("xm y+8 Checked", Tr("Add a Start menu shortcut", "Dodaj skrót w menu Start"))
cRun := g.AddCheckbox("xm y+8 Checked", Tr("Run MacroPad when finished", "Uruchom MacroPad po instalacji"))
bOk := g.AddButton("xm y+22 w130 Default", Installed != "" ? Tr("Update", "Aktualizuj") : Tr("Install", "Zainstaluj"))
bUn := g.AddButton("x+8 w130", Tr("Uninstall", "Odinstaluj"))
bUn.Enabled := (Installed != "")
bCancel := g.AddButton("x+8 w100", Tr("Close", "Zamknij"))
bBrowse.OnEvent("Click", (*) => (d := DirSelect("*" eDir.Value, 3, Tr("Install folder", "Folder instalacji")), d != "" ? eDir.Value := d "\MacroPad" : 0))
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
        MsgBox(Format(Tr("MacroPad is installed in`n{1}`n`nIts icon is in the notification area (tray).", "MacroPad jest zainstalowany w`n{1}`n`nJego ikona jest w obszarze powiadomień."), InstDir), AppName, 0x40)
    ExitApp()
}

RunUninstallFromWindow() {
    if (MsgBox(Tr("Remove MacroPad from this computer?`n(Your profiles.ini stays.)", "Usunąć MacroPad z tego komputera?`n(Twój plik profiles.ini zostanie.)"), AppName, 0x24) = "Yes") {
        DoUninstall()
        MsgBox(Tr("MacroPad was removed.", "MacroPad został usunięty."), AppName, 0x40)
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
            if (Lang = "pl")
                FileInstall("..\profiles.ini", InstDir "\profiles.ini", 0)
            else
                FileInstall("..\profiles.en.ini", InstDir "\profiles.ini", 0)
        if A_IsCompiled
            FileCopy(A_ScriptFullPath, InstDir "\macropad-setup.exe", 1)
    } catch as e {
        if !Silent
            MsgBox(Format(Tr("Could not install:`n{1}", "Nie udało się zainstalować:`n{1}"), e.Message), AppName, 0x10)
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
