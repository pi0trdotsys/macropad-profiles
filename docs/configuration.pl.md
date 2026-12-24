# Konfiguracja

[🇬🇧 English](configuration.md) · 🇵🇱 Polski

Wszystkie ustawienia są w `profiles.ini`. Większość zmienisz w oknie **Ustawienia…**, a plik możesz też edytować samodzielnie: **Narzędzia → Edytuj profiles.ini** w menu. Program zauważa zapis pliku i go sprawdza. Gdy znajdzie błąd, pokazuje komunikat i zostaje przy poprzedniej wersji.

Plik leży obok programu. Jeśli uruchomisz samo `macropad.exe`, utworzy ono plik w `%APPDATA%\MacroPad`.

## Ustawienia ogólne

```ini
[settings]
Order=Media, Edytor, Claude Code        ; kolejność profili
LongPressMs=600                         ; jak długo trzymać pokrętło, w milisekundach
AutoSwitch=0                            ; 1 = podążaj za aktywnym programem
Hud=auto                                ; auto (znika) | pinned (zostaje przygaszony) | off
HudAutoHideMs=2500                      ; jak długo panel zostaje po naciśnięciu klawisza
HudCollapse=1                           ; 0 = nie zwijaj panelu do pigułki
HudSize=85                              ; rozmiar w procentach, od 50 do 150
HudIdleOpacity=55                       ; procent, dla ustawienia "pinned"
HudInFullscreen=0                       ; 1 = pokazuj panel nad oknami pełnoekranowymi
OverlayPos=bottom-right                 ; top-left | top-right | bottom-left | bottom-right
AlbumArt=1                              ; 0 = bez okładki albumu
Language=auto                           ; auto (jak Windows) | en | pl
Theme=dark                              ; dark | light | glass | compact
AccentSource=profile                    ; profile | app (ikona aktywnego programu) | wallpaper
Sound=0                                 ; 1 = cichy dźwięk przy zmianie profilu lub trybu
DoubleTapMs=300                         ; czas czekania na drugie stuknięcie
RepeatDelayMs=400                       ; klawisze z Repeat=...: opóźnienie przed powtarzaniem
RepeatMs=80                             ; i czas między powtórzeniami
KnobAccelMax=4                          ; najwięcej powtórzeń przy szybkim obrocie
PadId=1189:8890                         ; USB ID dla wskaźnika połączenia

[apps]                                  ; używane, gdy AutoSwitch jest włączone
obs64.exe=OBS
```

## Profile

Profil to sekcja z własną nazwą:

```ini
[Edytor]
Accent=#a371f7                          ; kolor profilu
Modes=Zoom, Pędzel
C=@cycle-mode | Mode                    ; tekst po "|" widać na panelu
K1=^c | Copy
L.Zoom=^{WheelDown}                     ; tylko w trybie Zoom
R.Zoom=^{WheelUp}
K2@Photoshop.exe=^+n                    ; tylko w Photoshopie
```

`K1`, `K2` i `K3` to klawisze, `L` i `R` to obrót pokrętła w lewo i w prawo, a `C` to jego naciśnięcie.

Gdy pasuje kilka wierszy, wygrywa najdokładniejszy: `K1.Tryb@program.exe`, potem `K1@program.exe`, potem `K1.Tryb`, a na końcu `K1`.

## Akcje

| Wartość | Co robi |
|---|---|
| `^c`, `{Enter}`, `+{Tab}` | naciska klawisze zapisane jak w poleceniu [`Send`](https://www.autohotkey.com/docs/v2/lib/Send.htm) AutoHotkey |
| `send:KLAWISZE` | to samo, zapisane wprost |
| `text:cześć` | wpisuje tekst |
| `run:C:\sciezka\program.exe` | otwiera program, plik lub stronę |
| `@cycle-mode` | następny tryb profilu |
| `@next-profile` | następny profil |
| `@cmd-prev` `@cmd-next` `@cmd-send` | wybór i wpisanie polecenia z listy `Commands`, w trybie podanym w `CommandMode` |
| `-` | nic nie robi |

## Warstwy, podwójne stuknięcia i makra

```ini
K1.Shift=^x | Cut                       ; gdy trzymasz pokrętło
K2.Double=seq:{Esc};;wait:120;;{Esc}    ; dwa szybkie stuknięcia
```

- `Shift` działa, gdy trzymasz pokrętło. Jeśli puścisz je bez naciskania klawisza, program przejdzie do następnego profilu.
- `Double` działa dla trzech klawiszy. Klawisz z taką akcją czeka `DoubleTapMs`, zanim zrobi to, co zwykle.
- `seq:` wykonuje kroki rozdzielone `;;`. Krok to dowolna akcja z tabeli albo `wait:` z czasem w milisekundach. Krok `text:` nie może zawierać `;;`.

## Przytrzymanie klawiszy i pokrętło

Wpisz te wiersze w profilu albo w `[settings]` dla wszystkich profili:

```ini
Repeat=K1,K2        ; te klawisze powtarzają się, gdy je trzymasz, nie razem z .Double
KnobDiv=2           ; jedna akcja na 2 kroki pokrętła
KnobAccel=1         ; szybki obrót powtarza akcję, najwyżej KnobAccelMax razy
```

## Ikony

Etykieta taka jak `[mic] Mute` rysuje ikonę nad tekstem. Możesz użyć: `mic` `cam` `hand` `prev` `next` `play` `playpause` `pause` `mute` `volup` `voldown` `share` `close` `tab` `copy` `paste` `rec`.

## Menu programu

Kliknij prawym przyciskiem ikonę obok zegara:

- **Profile**, **Zmieniaj profil razem z programem**, **Uruchamiaj z Windows** i **Ustawienia…**
- **Wygląd:** widoczność, motyw, rozmiar, kolor akcentu, język i **Przywróć położenie**, które odkłada panel do rogu ekranu. To samo robi kliknięcie panelu prawym przyciskiem.
- **Narzędzia:** eksport i import profilu, **Zaprogramuj pad…**, **Raport diagnostyczny…**, **Podgląd przycisków (diagnostyka)**, **Edytuj profiles.ini** i **Sprawdź aktualizacje**
- **Jak to działa…** (przewodnik), **Uruchom ponownie** i **Zakończ**

Gdy pad jest odłączony, ikona zmienia się w szary pierścień.

## Sprawdzanie pliku

```powershell
.\macropad.exe --selftest                            # sprawdza profiles.ini
.\macropad.exe --resolve "Claude Code" K1 Komendy    # pokazuje, co robi przycisk, tutaj @cmd-send
.\macropad.exe --check-profile discord.ini           # sprawdza profil przed importem
```
