# Development

🇬🇧 English · [🇵🇱 Polski](development.pl.md)

## Files

```
macropad.ahk                 the program
profiles.ini                 default profiles and actions
ch57x-config.yaml            keys written to the pad (F13 to F18)
scripts/install.ps1          installation and flashing
scripts/doctor.ps1           health check
scripts/build.ps1            builds macropad.exe and macropad-setup.exe
scripts/setup.ahk            source of macropad-setup.exe
scripts/media-helper.ps1     reads the current track from Windows
scripts/render-check.ps1     compares pictures of the panel
scripts/winget-*.ps1         winget manifests and submission
docs/gallery/                ready profiles to import
tests/                       expected actions and reference pictures
```

## Build

```powershell
.\scripts\build.ps1
```

The script downloads Ahk2Exe and AutoHotkey v2 and writes `macropad.exe` and `macropad-setup.exe` to `dist`.

## Tests

`tests\resolve.txt` lists the action that each button should have. `macropad.exe --test tests\resolve.txt` checks the list.

`render-check.ps1` draws seven versions of the panel and compares them with the pictures in `tests\golden`:

```powershell
.\scripts\render-check.ps1 -Exe dist\macropad.exe
.\scripts\render-check.ps1 -Exe dist\macropad.exe -Update    # after an intended change of the look
```

## CI

[`ci.yml`](../.github/workflows/ci.yml) checks the PowerShell scripts, builds both programs, tests the installer, the profiles, the actions and the gallery, draws the panel and validates the keys for the pad with the flashing tool.

The panel looks slightly different on the CI computer, so the comparison needs its own reference pictures. Run the *goldens* workflow once in the Actions tab and merge the branch it creates. From then on CI also compares the pictures.

## Releases

A tag that starts with `v` creates a release with the programs, the scripts, the default files and `winget-manifests.zip`.

- **Signing:** CI signs both `.exe` files when the repository has the secrets `SIGN_CERT_BASE64` (a `.pfx` file in base64) and `SIGN_CERT_PASSWORD`. Without them the files are not signed.
- **winget:** `.\scripts\winget-submit.ps1 -Version X.Y.Z` downloads the manifests from the release, checks them and opens a pull request in `microsoft/winget-pkgs` from your GitHub account.

## Gallery

Add a profile as an `.ini` file in `docs/gallery` and describe it in `index.json`. CI checks every file with `macropad.exe --check-profile`. `docs/index.html` is a ready page for the gallery. To publish it, turn on GitHub Pages for the `docs` folder of the `main` branch.
