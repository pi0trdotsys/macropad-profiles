<#
.SYNOPSIS  Submits a released version of macropad to microsoft/winget-pkgs (opens a pull request from YOUR GitHub account).
.EXAMPLE   .\winget-submit.ps1 -Version 1.5.0
Needs: winget, a GitHub token with public_repo scope (wingetcreate asks for it once, or pass -Token).
First release of the package: the manifests from the release are submitted as new.
Later releases: wingetcreate updates the existing package.
#>
param(
    [Parameter(Mandatory)][string]$Version,
    [string]$Token
)
$ErrorActionPreference = 'Stop'
$Version = $Version.TrimStart('v')
$id = 'pi0trdotsys.MacroPad'
if (-not (Get-Command wingetcreate -ErrorAction SilentlyContinue)) { winget install --id Microsoft.WingetCreate -e --accept-source-agreements --accept-package-agreements }
$work = Join-Path ([IO.Path]::GetTempPath()) "macropad-winget-$Version"
New-Item -ItemType Directory -Force $work | Out-Null
$url = "https://github.com/pi0trdotsys/macropad-profiles/releases/download/v$Version"
Invoke-WebRequest "$url/winget-manifests.zip" -OutFile "$work\m.zip"
Expand-Archive "$work\m.zip" "$work\manifests" -Force
winget validate --manifest "$work\manifests"
if ($LASTEXITCODE -ne 0) { throw 'manifest validation failed' }
$extra = if ($Token) { @('--token', $Token) } else { @() }
$exists = (winget show --id $id -e --source winget 2>$null) -and $LASTEXITCODE -eq 0
if ($exists) { wingetcreate update $id --version $Version --urls "$url/macropad.exe" --submit @extra }
else         { wingetcreate submit "$work\manifests" @extra }
