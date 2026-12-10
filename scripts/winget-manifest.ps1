<#
.SYNOPSIS  Generates the winget manifests (portable exe) for a release of macropad.
.EXAMPLE   .\winget-manifest.ps1 -Version 1.2.0 -Exe .\dist\macropad.exe -OutDir .\winget
           Then submit them with:  wingetcreate submit .\winget   (opens a pull request to microsoft/winget-pkgs)
#>
param(
    [Parameter(Mandatory)][string]$Version,
    [Parameter(Mandatory)][string]$Exe,
    [string]$OutDir = (Join-Path $PSScriptRoot '..\winget')
)
$ErrorActionPreference = 'Stop'
$Version = $Version.TrimStart('v')
$hash = (Get-FileHash $Exe -Algorithm SHA256).Hash
$id   = 'pi0trdotsys.MacroPad'
$url  = "https://github.com/pi0trdotsys/macropad-profiles/releases/download/v$Version/macropad.exe"
New-Item -ItemType Directory -Force $OutDir | Out-Null

@"
PackageIdentifier: $id
PackageVersion: $Version
DefaultLocale: en-US
ManifestType: version
ManifestVersion: 1.6.0
"@ | Set-Content (Join-Path $OutDir "$id.yaml") -Encoding utf8

@"
PackageIdentifier: $id
PackageVersion: $Version
InstallerType: portable
Commands:
- macropad
Installers:
- Architecture: x64
  InstallerUrl: $url
  InstallerSha256: $hash
ManifestType: installer
ManifestVersion: 1.6.0
"@ | Set-Content (Join-Path $OutDir "$id.installer.yaml") -Encoding utf8

@"
PackageIdentifier: $id
PackageVersion: $Version
PackageLocale: en-US
Publisher: pi0trdotsys
PublisherUrl: https://github.com/pi0trdotsys
PackageName: MacroPad
PackageUrl: https://github.com/pi0trdotsys/macropad-profiles
License: MIT
LicenseUrl: https://github.com/pi0trdotsys/macropad-profiles/blob/main/LICENSE
ShortDescription: Profiles, layers and an on-screen HUD for cheap 3-key + knob CH552 macro pads.
Tags:
- macropad
- macro
- autohotkey
- ch552
ManifestType: defaultLocale
ManifestVersion: 1.6.0
"@ | Set-Content (Join-Path $OutDir "$id.locale.en-US.yaml") -Encoding utf8

Write-Host "Manifests for v$Version written to $OutDir (sha256 $hash)"
