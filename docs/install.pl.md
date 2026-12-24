# Opcje instalacji

[🇬🇧 English](install.md) · 🇵🇱 Polski

Najszybszy sposób opisuje [README](../README.pl.md#jak-zacząć). Ta strona zawiera całą resztę.

## Opcje install.ps1

| Opcja | Co robi |
|---|---|
| `-Exe` | używa skompilowanego `macropad.exe`, więc AutoHotkey nie jest potrzebny |
| `-SkipFlash` | nie rusza UsbDk, narzędzia do wgrywania ani pada |
| `-NoAutostart` | nie dodaje programu do autostartu |
| `-Force` | zastępuje Twój `profiles.ini` plikiem domyślnym |
| `-DryRun` | tylko pokazuje, co by się stało |
| `-InstallDir` | inny folder. Domyślny to `%USERPROFILE%\MacroPad` |

## macropad-setup.exe

Instalator z [najnowszego wydania](https://github.com/pi0trdotsys/macropad-profiles/releases/latest) działa dla bieżącego użytkownika i nie wymaga uprawnień administratora. Pozwala wybrać folder, skrót w menu Start i autostart oraz dodaje program do listy zainstalowanych aplikacji. Aktualizacja zachowuje Twój `profiles.ini`.

Nie wgrywa klawiszy do pada. Nowy pad trzeba raz przygotować skryptem `install.ps1` albo ręcznie, jak opisano niżej.

Bez żadnych okien:

```powershell
.\macropad-setup.exe /S /dir=C:\Tools\MacroPad /nostartup /nomenu /norun
.\macropad-setup.exe /uninstall /S
```

`/uninstall` zostawia Twoje profile. Dodaj `/purge`, żeby usunąć także je.

## Ręcznie

1. `winget install AutoHotkey.AutoHotkey`
2. `winget install daynix.UsbDk`, a potem **uruchom ponownie Windows**.
3. Pobierz [ch57x-keyboard-tool](https://github.com/kriomant/ch57x-keyboard-tool/releases) i raz wgraj klawisze do pada:

   ```powershell
   Get-Content .\ch57x-config.yaml -Raw | .\ch57x-keyboard-tool.exe upload
   ```

4. Uruchom `macropad.ahk` albo `macropad.exe`. Żeby program startował z Windows, wybierz w jego menu **Start with Windows**.

## Warto wiedzieć

- Działa tylko jedna kopia programu. Gdy uruchomisz drugą, nowsza przejmie pracę.
- **Start with Windows** w menu dodaje lub usuwa skrót w folderze Autostart.
- `macropad.exe` działa bez innych plików. Tworzy wtedy swoje ustawienia w `%APPDATA%\MacroPad`.
- Pliki `.exe` mogą nie być podpisane. Windows SmartScreen może wtedy pokazać ostrzeżenie.
