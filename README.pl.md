<div align="center">

# macropad-profiles

**Zmienia tani pad z 3 klawiszami i pokrętłem w siedem padów w jednym, każdy do innego zadania.**

[🇬🇧 English](README.md) · 🇵🇱 Polski

[![CI](https://github.com/pi0trdotsys/macropad-profiles/actions/workflows/ci.yml/badge.svg)](https://github.com/pi0trdotsys/macropad-profiles/actions/workflows/ci.yml)
[![Wydanie](https://img.shields.io/github/v/release/pi0trdotsys/macropad-profiles)](https://github.com/pi0trdotsys/macropad-profiles/releases/latest)
![Windows 11](https://img.shields.io/badge/Windows-11-0078D4)
![AutoHotkey v2](https://img.shields.io/badge/AutoHotkey-v2-334455?logo=autohotkey&logoColor=white)
[![Licencja](https://img.shields.io/github/license/pi0trdotsys/macropad-profiles)](LICENSE)

[**Pobierz**](https://github.com/pi0trdotsys/macropad-profiles/releases/latest) · [Konfiguracja](docs/configuration.pl.md) · [Galeria profili](docs/gallery/) · [Zgłoś problem](https://github.com/pi0trdotsys/macropad-profiles/issues)

</div>

Taki pad pamięta tylko jeden zestaw klawiszy, więc prosto z pudełka umie robić tylko jedno. Tutaj raz wgrywasz do niego neutralne klawisze, a o tym, co robią, decyduje mały program w Windows. Te same trzy klawisze i pokrętło wyciszają rozmowę, przełączają utwór, cofają zmianę albo zmieniają scenę w OBS, zależnie od profilu. Mały panel na ekranie zawsze pokazuje, co teraz robi każdy klawisz.

Projekt powstał dla przewodowych padów z układem CH552, sprzedawanych na AliExpress (USB ID `1189:8890`).

## Zrzuty ekranu

| Spotkania | Muzyka | Claude Code |
|:---:|:---:|:---:|
| <img src="docs/hud-spotkania.png" alt="Profil Spotkania: wyciszenie, kamera i podniesienie ręki na klawiszach, głośność na pokrętle" width="270"> | <img src="docs/hud-media.png" alt="Profil Media: poprzedni, odtwarzanie lub pauza i następny na klawiszach, głośność na pokrętle" width="270"> | <img src="docs/hud-claude.png" alt="Profil Claude Code: Enter, Esc i Shift+Tab na klawiszach, góra i dół na pokrętle" width="270"> |
| **Edycja** | **OBS** | **Okna** |
| <img src="docs/hud-editor.png" alt="Profil Edytor: kopiowanie, wklejanie i cofanie na klawiszach, powiększenie na pokrętle" width="270"> | <img src="docs/hud-obs.png" alt="Profil OBS: trzy sceny na klawiszach, poprzednia i następna scena na pokrętle, mikrofon pod jego naciśnięciem" width="270"> | <img src="docs/hud-windows.png" alt="Profil Okna: poprzednia karta, następna karta i pulpit na klawiszach, pulpity wirtualne na pokrętle" width="270"> |

<p align="center">
  <img src="docs/hud-pill.png" alt="Panel zwinięty do pigułki z bieżącym utworem, trzema klawiszami i pokrętłem" width="400"><br>
  <sub>Panel może być widoczny cały czas. Zwija się wtedy do takiej pigułki, gdy nie używasz pada</sub>
</p>

## Funkcje

- **Siedem gotowych profili:** media, edycja, montaż wideo, OBS, Claude Code, spotkania i okna.
- **Może podążać za programami.** Otwierasz Teams i pad dostaje klawisze do spotkań. Wychodzisz i wraca poprzedni profil.
- **Więcej niż trzy akcje na trzech klawiszach.** Przytrzymaj pokrętło, a dostaniesz drugą warstwę. Stuknij klawisz dwa razy, a zrobi coś innego.
- **Panel na ekranie** z nazwami klawiszy, ikonami, głośnością i bieżącym utworem. Możesz go klikać jak pada i przeciągnąć w dowolne miejsce.
- **Ikony, które mówią prawdę.** Odtwarzanie, wyciszenie i głośność podążają za systemem, a wyciszony mikrofon robi się czerwony.
- **Pokrętło z trybami.** Jedno naciśnięcie przełącza je na przykład między powiększeniem, rozmiarem pędzla i osią czasu. Możesz też ustawić, jak szybko reaguje.
- **Makra.** Jeden klawisz może wykonać kilka kroków z przerwami między nimi.
- **Wszystko w jednym pliku tekstowym.** Zapisujesz `profiles.ini` i zmiany od razu działają. Gdy w pliku jest błąd, program zostaje przy ostatniej dobrej wersji.
- **Okno ustawień z podglądem na żywo**, cztery motywy oraz eksport i import pojedynczych profili.
- **Kontrola stanu.** Jeden skrypt sprawdza pada, sterownik, program i ustawienia.

## Jak zacząć

### Czego potrzebujesz

Windows 11 z `winget`, Git oraz pad na kablu USB, który przesyła dane.

### Instalacja

```powershell
git clone https://github.com/pi0trdotsys/macropad-profiles
cd macropad-profiles
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1
```

Skrypt instaluje AutoHotkey v2 i UsbDk, pobiera narzędzie do wgrywania, zapisuje klawisze w padzie, dodaje program do autostartu i go uruchamia. **Jeśli UsbDk właśnie się zainstalował, uruchom ponownie Windows i jeszcze raz włącz skrypt.** Dopiero wtedy klawisze trafią do pada.

Twój pad ma już wgrane klawisze? Wystarczy `macropad-setup.exe` z [najnowszego wydania](https://github.com/pi0trdotsys/macropad-profiles/releases/latest). Nie potrzebuje AutoHotkey ani uprawnień administratora. Opcje instalatora, cichą i ręczną instalację opisuje [docs/install.pl.md](docs/install.pl.md).

### Pierwsze kroki

1. Znajdź ikonę programu obok zegara. **How it works…** w jej menu pokazuje krótki przewodnik.
2. Przytrzymaj chwilę pokrętło i puść, żeby przejść do następnego profilu. To samo robi `Ctrl`+`Alt`+`P`.
3. Włącz w menu **Auto-switch by app**, jeśli profile mają podążać za programami.
4. Gdy coś nie działa, uruchom `powershell -File .\scripts\doctor.ps1`.

### Aktualizacja

```powershell
git pull
powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1 -SkipFlash
```

Jeśli korzystasz z `macropad-setup.exe`, pobierz nowy plik i go uruchom. Oba sposoby zachowują Twój `profiles.ini`.

## Jak to działa

```
 ┌─────┐ ┌─────┐ ┌─────┐      ╭───╮
 │ F13 │ │ F14 │ │ F15 │      │ ◉ │  F16 ↺   F17 ↻   F18 ●
 └─────┘ └─────┘ └─────┘      ╰───╯
```

Pad wysyła klawisze od F13 do F18, których zwykłe klawiatury nie mają. Program je przechwytuje i wybiera akcję na podstawie profilu, jego trybu i aktywnego programu. Dlatego nie musisz już nigdy niczego wgrywać do pada.

<p align="center">
  <img src="docs/macropad.svg" alt="Schemat: pad wysyła przez USB klawisze od F13 do F18 do macropad.ahk, który stosuje aktywny profil" width="900">
</p>

## Profile

Program mówi po polsku i po angielsku: tak jak Windows albo jak wybierzesz w **Wygląd → Language · Język**. Poza polskim Windows gotowe profile dostają angielskie nazwy. Żeby zmienić nazwę, popraw sekcję profilu, `Order` i `[apps]` w `profiles.ini`.

| Profil | Klawisze 1 / 2 / 3 | Pokrętło ↺ / ↻ | Naciśnięcie pokrętła |
|---|---|---|---|
| `Media` | poprzedni · odtwarzanie lub pauza · następny | głośność | wyciszenie |
| `Edytor` | kopiuj · wklej · cofnij | powiększenie, rozmiar pędzla lub oś czasu | następny tryb |
| `Montaż` | `J` · `K` · `L` | klatka lub punkt cięcia | następny tryb |
| `OBS` | scena 1 · 2 · 3 | poprzednia lub następna scena | wyciszenie mikrofonu |
| `Claude Code` | `Enter` · `Esc` · `Shift`+`Tab` | `↑` `↓`, przewijanie lub polecenia z ukośnikiem | następny tryb |
| `Spotkania` | wyciszenie · kamera · podniesienie ręki | głośność | wyciszenie, w Teams i Zoom udostępnianie ekranu |
| `Okna` | poprzednia karta · następna karta · pulpit | pulpity wirtualne | widok zadań |

W trybie `Komendy` profilu `Claude Code` pokrętło wybiera polecenie, na przykład `/clear` albo `/compact`, a klawisz 1 wpisuje je i naciska Enter.

Więcej profili czeka w [galerii](docs/gallery/): Discord, VS Code, przeglądarka i prezentacje. Pobierz jeden z nich i wybierz w menu **Narzędzia → Importuj profil…**.

<details>
<summary><b>Skróty do ustawienia w OBS</b></summary>

Przypisz je w OBS w **Ustawienia → Skróty klawiszowe**:

| Klawisze | Działanie |
|---|---|
| `Ctrl`+`Alt`+`Shift`+`1` / `2` / `3` | scena 1 / 2 / 3 |
| `Ctrl`+`Alt`+`Shift`+`4` / `5` | poprzednia / następna scena |
| `Ctrl`+`Alt`+`Shift`+`0` | wyciszenie lub włączenie mikrofonu |

</details>

<details>
<summary><b>Klawisze spotkań w poszczególnych programach</b></summary>

| Program | Wyciszenie | Kamera | Podniesienie ręki | Naciśnięcie pokrętła |
|---|---|---|---|---|
| Teams | `Ctrl`+`Shift`+`M` | `Ctrl`+`Shift`+`O` | `Ctrl`+`Shift`+`K` | udostępnianie ekranu, `Ctrl`+`Shift`+`E` |
| Zoom | `Alt`+`A` | `Alt`+`V` | `Alt`+`Y` | udostępnianie ekranu, `Alt`+`S` |
| inne, na przykład Meet w przeglądarce | `Ctrl`+`D` | `Ctrl`+`E` | `Ctrl`+`Alt`+`H` | wyciszenie systemu |

</details>

## Konfiguracja

Użyj **Ustawienia…** w menu albo zmień `profiles.ini`:

```ini
[Edytor]
Accent=#a371f7                  ; kolor tego profilu
K1=^c | Copy                    ; Ctrl+C i nazwa widoczna na panelu
K1.Shift=^x | Cut               ; gdy trzymasz pokrętło
K2@Photoshop.exe=^+n            ; tylko w Photoshopie
```

Wszystkie ustawienia, akcje, ikony i makra opisuje [docs/configuration.pl.md](docs/configuration.pl.md).

## Zgodne pady

| USB ID | Pad | Stan |
|---|---|---|
| `1189:8890` | 3 klawisze i pokrętło (CH552) | **sprawdzony** |
| `1189:8840` | rodzina CH57x | obsługuje go narzędzie do wgrywania, tu niesprawdzony |
| `1189:8842` | rodzina CH57x | obsługuje go narzędzie do wgrywania, tu niesprawdzony |

`doctor.ps1` pokazuje ID Twojego pada. Pad z większą liczbą klawiszy wymaga innego układu w `ch57x-config.yaml` i dodatkowych przycisków w programie.

## Rozwiązywanie problemów

Zacznij od `scripts\doctor.ps1`, który sprawdza większość tych rzeczy.

- **`find USB device / Entity not found`:** brakuje UsbDk albo jeszcze nie działa. Zainstaluj go i uruchom ponownie Windows.
- **`CH57x keyboard device not found`:** odłącz pada i podłącz go ponownie. Jeśli to nie pomaga, uruchom ponownie Windows.
- **`Several compatible devices are found`:** uruchom ponownie Windows i spróbuj jeszcze raz. Gdy błąd wraca, dodaj `--address` z jednym z podanych adresów.
- **Narzędzie do wgrywania się zawiesza:** podłącz pada ponownie albo zrestartuj komputer. Instalator sam przerywa po 25 sekundach.
- **Klawisze są wgrane, ale nic się nie dzieje:** włącz **Narzędzia → Podgląd przycisków (diagnostyka)**. Jeśli po naciśnięciu klawiszy nie widać nazw, wgrywanie się nie udało.
- **Profile zmieniają się same:** sprawdź, czy **Auto-switch by app** jest wyłączone i czy działa tylko jedna kopia programu.
- **Przytrzymanie pokrętła nic nie robi:** niektóre pady zgłaszają naciśnięcie i puszczenie w tej samej chwili. Użyj menu albo `Ctrl`+`Alt`+`P`.
- **Antywirus ostrzega przed plikiem `.exe`:** zdarza się to ze skompilowanymi programami AutoHotkey. Użyj `macropad.ahk` albo zbuduj `.exe` samodzielnie.

## Prywatność

Program działa bez internetu. Łączy się z siecią tylko wtedy, gdy klikniesz **Check for updates**, i pyta wtedy GitHuba jedynie o najnowszą wersję. Skrypt instalacyjny pobiera AutoHotkey, UsbDk i narzędzie do wgrywania.

Tytuł utworu i okładka pochodzą z Windows i zostają na Twoim komputerze. Raport diagnostyczny wymienia programy, w których używasz pada. Nigdy nie jest wysyłany sam, więc przeczytaj go, zanim gdzieś go wkleisz.

## Technologie

- AutoHotkey v2: program, panel i instalator
- PowerShell: skrypty instalacji, kontroli stanu, budowania i odczytu mediów
- [ch57x-keyboard-tool](https://github.com/kriomant/ch57x-keyboard-tool) i UsbDk do wgrywania klawiszy

## Dla deweloperów

```powershell
.\scripts\build.ps1                              # tworzy dist\macropad.exe i dist\macropad-setup.exe
.\dist\macropad.exe --selftest                   # sprawdza profiles.ini
.\dist\macropad.exe --test tests\resolve.txt     # sprawdza, co robi każdy przycisk
```

[CI](.github/workflows/ci.yml) uruchamia te testy przy każdej zmianie. Listę plików, testy obrazów, podpisywanie i winget opisuje [docs/development.pl.md](docs/development.pl.md).

## Status projektu

Aktywny, używany z jednym padem, `1189:8890`. Tytuł utworu i okładka wymagają `media-helper.ps1`, który jest wbudowany w `.exe`. Wersja ze skryptem `install.ps1` jeszcze go nie kopiuje.

## Licencja

[MIT](LICENSE)
