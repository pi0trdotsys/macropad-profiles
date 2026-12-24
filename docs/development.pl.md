# Dla deweloperów

[🇬🇧 English](development.md) · 🇵🇱 Polski

## Pliki

```
macropad.ahk                 program
profiles.ini                 domyślne profile i akcje
ch57x-config.yaml            klawisze zapisywane w padzie (od F13 do F18)
scripts/install.ps1          instalacja i wgrywanie klawiszy
scripts/doctor.ps1           kontrola stanu
scripts/build.ps1            buduje macropad.exe i macropad-setup.exe
scripts/setup.ahk            źródło macropad-setup.exe
scripts/media-helper.ps1     odczytuje z Windows bieżący utwór
scripts/render-check.ps1     porównuje obrazy panelu
scripts/winget-*.ps1         manifesty winget i ich zgłaszanie
docs/gallery/                gotowe profile do importu
tests/                       oczekiwane akcje i obrazy wzorcowe
```

## Budowanie

```powershell
.\scripts\build.ps1
```

Skrypt pobiera Ahk2Exe i AutoHotkey v2 oraz zapisuje `macropad.exe` i `macropad-setup.exe` w `dist`.

## Testy

`tests\resolve.txt` zawiera listę akcji, które powinny mieć przyciski. Sprawdza ją `macropad.exe --test tests\resolve.txt`.

`render-check.ps1` rysuje siedem wersji panelu i porównuje je z obrazami w `tests\golden`:

```powershell
.\scripts\render-check.ps1 -Exe dist\macropad.exe
.\scripts\render-check.ps1 -Exe dist\macropad.exe -Update    # po zamierzonej zmianie wyglądu
```

## CI

[`ci.yml`](../.github/workflows/ci.yml) sprawdza skrypty PowerShell, buduje oba programy, testuje instalator, profile, akcje i galerię, rysuje panel i sprawdza klawisze dla pada narzędziem do wgrywania.

Panel wygląda na komputerze CI odrobinę inaczej, więc porównanie potrzebuje osobnych obrazów wzorcowych. Uruchom raz workflow *goldens* w zakładce Actions i scal gałąź, którą utworzy. Od tej pory CI będzie też porównywać obrazy.

## Wydania

Tag zaczynający się od `v` tworzy wydanie z programami, skryptami, domyślnymi plikami i `winget-manifests.zip`.

- **Podpisywanie:** CI podpisuje oba pliki `.exe`, gdy repozytorium ma sekrety `SIGN_CERT_BASE64` (plik `.pfx` w base64) i `SIGN_CERT_PASSWORD`. Bez nich pliki nie są podpisane.
- **winget:** `.\scripts\winget-submit.ps1 -Version X.Y.Z` pobiera manifesty z wydania, sprawdza je i otwiera pull request w `microsoft/winget-pkgs` z Twojego konta GitHub.

## Galeria

Dodaj profil jako plik `.ini` w `docs/gallery` i opisz go w `index.json`. CI sprawdza każdy plik poleceniem `macropad.exe --check-profile`. `docs/index.html` to gotowa strona galerii. Żeby ją opublikować, włącz GitHub Pages dla folderu `docs` w gałęzi `main`.
