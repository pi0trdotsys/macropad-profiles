#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent

; ============================================================
;  MacroPad - profile dla klawiatury 3 przyciski + pokretlo
;  Klawiatura (patrz ch57x-config.yaml) wysyla:
;    F13 = przycisk 1      F16 = pokretlo w lewo
;    F14 = przycisk 2      F17 = pokretlo w prawo
;    F15 = przycisk 3      F18 = klik pokretla
;  Ten program zamienia je na akcje zaleznie od aktywnego profilu.
;  Zmiana profilu: DLUGI klik pokretla, menu w zasobniku,
;  Ctrl+Alt+P, albo automatycznie po zmianie aktywnej aplikacji.
; ============================================================

; ---------------- USTAWIENIA ----------------
LongPressMs := 600          ; ile ms trzymac klik pokretla, by zmienic profil
AutoSwitch  := false        ; automatyczna zmiana profilu wg aplikacji (wlacz w menu zasobnika)
Debug       := false        ; pokazuje nazwe wcisnietego przycisku

ProfileOrder := ["Media", "Edytor", "Montaż", "OBS", "Claude Code", "Okna"]

; nazwa procesu -> profil (dopisz wlasne)
AppRules := [
    ["Resolve.exe",              "Montaż"],
    ["Adobe Premiere Pro.exe",   "Montaż"],
    ["Photoshop.exe",            "Edytor"],
    ["Illustrator.exe",          "Edytor"],
    ["obs64.exe",                "OBS"],
    ["Spotify.exe",              "Media"]
]

; ---------------- STAN ----------------
Profile    := "Media"
EditMode   := 1                          ; 1 zoom, 2 pedzel, 3 os czasu
EditModes  := ["Zoom", "Rozmiar pędzla", "Oś czasu"]
FrameCoarse := false                     ; Montaż: false = klatka, true = ciecie
LastExe    := ""
ToastGui   := ""

; ---------------- PROFILE ----------------
; Kazdy profil: K1, K2, K3 (przyciski), L, R (pokretlo), C (klik).
; Wartosc = tekst dla Send albo funkcja.
Actions := Map()

Actions["Media"] := Map(
    "K1", "{Media_Prev}",
    "K2", "{Media_Play_Pause}",
    "K3", "{Media_Next}",
    "L",  "{Volume_Down}",
    "R",  "{Volume_Up}",
    "C",  "{Volume_Mute}")

Actions["Edytor"] := Map(
    "K1", "^c",
    "K2", "^v",
    "K3", "^z",
    "L",  (*) => EditKnob(-1),
    "R",  (*) => EditKnob(1),
    "C",  (*) => CycleEditMode())

Actions["Montaż"] := Map(                ; J K L dziala w Resolve i Premiere
    "K1", "j",
    "K2", "k",
    "K3", "l",
    "L",  (*) => Send(FrameCoarse ? "{Up}" : "{Left}"),
    "R",  (*) => Send(FrameCoarse ? "{Down}" : "{Right}"),
    "C",  (*) => ToggleCoarse())

; OBS: przypisz w OBS (Ustawienia > Skroty) globalne skroty z tabeli w README
Actions["OBS"] := Map(
    "K1", "^!+1",
    "K2", "^!+2",
    "K3", "^!+3",
    "L",  "^!+4",                        ; poprzednia scena
    "R",  "^!+5",                        ; nastepna scena
    "C",  "^!+0")                        ; wycisz mikrofon

Actions["Claude Code"] := Map(
    "K1", "{Enter}",
    "K2", "{Esc}",
    "K3", "+{Tab}",                      ; zmiana trybu
    "L",  "{Up}",
    "R",  "{Down}",
    "C",  "^o")                          ; przelacz widok szczegolowy

Actions["Okna"] := Map(
    "K1", "^+{Tab}",                     ; poprzednia karta
    "K2", "^{Tab}",                      ; nastepna karta
    "K3", "#d",                          ; pulpit
    "L",  "^#{Left}",                    ; pulpit wirtualny w lewo
    "R",  "^#{Right}",                   ; pulpit wirtualny w prawo
    "C",  "#{Tab}")                      ; widok zadan

; ---------------- ZAPISANY STAN ----------------
; Ostatni profil i auto-przelaczanie przezywaja restart programu.
IniPath := A_ScriptDir "\macropad.ini"
saved := IniRead(IniPath, "state", "profile", "Media")
if Actions.Has(saved)
    Profile := saved
AutoSwitch := IniRead(IniPath, "state", "auto", AutoSwitch ? "1" : "0") = "1"

; ---------------- AKCJE POMOCNICZE ----------------
EditKnob(dir) {
    if EditMode = 1
        Send(dir > 0 ? "^{WheelUp}" : "^{WheelDown}")
    else if EditMode = 2
        Send(dir > 0 ? "]" : "[")
    else
        Send(dir > 0 ? "+{WheelDown}" : "+{WheelUp}")
}

CycleEditMode() {
    global EditMode
    EditMode := Mod(EditMode, EditModes.Length) + 1
    Toast("Pokrętło: " EditModes[EditMode])
}

ToggleCoarse() {
    global FrameCoarse
    FrameCoarse := !FrameCoarse
    Toast(FrameCoarse ? "Pokrętło: cięcia" : "Pokrętło: klatki")
}

; ---------------- OBSLUGA PRZYCISKOW ----------------
Keys := Map("F13", "K1", "F14", "K2", "F15", "K3",
            "F16", "L",  "F17", "R",  "F18", "C")

for physKey, btn in Keys
    Hotkey("$" physKey, OnPress.Bind(physKey, btn))

OnPress(physKey, btn, *) {
    if btn = "C" {
        ; KeyWait zwraca 0, gdy po limicie czasu klawisz nadal jest wcisniety
        if !KeyWait(physKey, "T" (LongPressMs / 1000)) {
            NextProfile()
            KeyWait(physKey)
            return
        }
    }
    if Debug
        Toast(btn)
    Dispatch(btn)
}

Dispatch(btn) {
    act := Actions[Profile][btn]
    if IsObject(act)
        act()
    else
        Send(act)
}

; ---------------- ZMIANA PROFILU ----------------
SetProfile(name) {
    global Profile
    Profile := name
    IniWrite(name, IniPath, "state", "profile")
    Toast("Profil: " name)
    UpdateTray()
}

NextProfile(*) {
    i := 0
    for idx, n in ProfileOrder
        if n = Profile
            i := idx
    SetProfile(ProfileOrder[Mod(i, ProfileOrder.Length) + 1])
}

^!p::NextProfile()

AutoCheck() {
    global LastExe
    if !AutoSwitch
        return
    try exe := WinGetProcessName("A")
    catch
        return
    if exe = LastExe
        return
    LastExe := exe
    for rule in AppRules
        if rule[1] = exe {
            if Profile != rule[2]
                SetProfile(rule[2])
            return
        }
}
SetTimer(AutoCheck, 300)

; ---------------- POWIADOMIENIE ----------------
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

; ---------------- MENU W ZASOBNIKU ----------------
A_TrayMenu.Delete()
for n in ProfileOrder
    A_TrayMenu.Add(n, ((name, *) => SetProfile(name)).Bind(n))
A_TrayMenu.Add()
A_TrayMenu.Add("Auto-przełączanie wg aplikacji", (*) => ToggleAuto())
A_TrayMenu.Add("Podgląd przycisków (diagnostyka)", (*) => ToggleDebug())
A_TrayMenu.Add()
A_TrayMenu.Add("Zakończ", (*) => ExitApp())

ToggleAuto() {
    global AutoSwitch
    AutoSwitch := !AutoSwitch
    IniWrite(AutoSwitch ? "1" : "0", IniPath, "state", "auto")
    UpdateTray()
}

ToggleDebug() {
    global Debug
    Debug := !Debug
    UpdateTray()
}

UpdateTray() {
    for n in ProfileOrder
        A_TrayMenu.Uncheck(n)
    A_TrayMenu.Check(Profile)
    if AutoSwitch
        A_TrayMenu.Check("Auto-przełączanie wg aplikacji")
    else
        A_TrayMenu.Uncheck("Auto-przełączanie wg aplikacji")
    if Debug
        A_TrayMenu.Check("Podgląd przycisków (diagnostyka)")
    else
        A_TrayMenu.Uncheck("Podgląd przycisków (diagnostyka)")
    A_IconTip := "MacroPad: " Profile
}

UpdateTray()
Toast("MacroPad: " Profile)
