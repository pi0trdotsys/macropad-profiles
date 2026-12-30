<#
.SYNOPSIS
  Compiles macropad.ahk to dist\macropad.exe with Ahk2Exe and copies the files
  that must sit next to it. Used locally and by CI.
#>
[CmdletBinding()]
param(
    [string]$OutDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'dist')
)

$ErrorActionPreference = 'Stop'
$root  = Split-Path -Parent $PSScriptRoot
$cache = Join-Path $root '.cache'
$ua    = @{ 'User-Agent' = 'macropad-profiles-build' }
if ($env:GH_TOKEN) { $ua['Authorization'] = "Bearer $env:GH_TOKEN" }   # avoids API rate limits on CI
New-Item -ItemType Directory -Force $cache, $OutDir | Out-Null

# --- Ahk2Exe ---------------------------------------------------
$a2eDir = Join-Path $cache 'ahk2exe'
$a2e    = Join-Path $a2eDir 'Ahk2Exe.exe'
if (-not (Test-Path $a2e)) {
    Write-Host 'Downloading Ahk2Exe...'
    $rel   = Invoke-RestMethod 'https://api.github.com/repos/AutoHotkey/Ahk2Exe/releases/latest' -Headers $ua
    $asset = $rel.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1
    $zip   = Join-Path $cache 'ahk2exe.zip'
    Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
    Expand-Archive $zip -DestinationPath $a2eDir -Force
}

# --- AutoHotkey v2 base ----------------------------------------
$ahkDir = Join-Path $cache 'ahk2'
$base   = Join-Path $ahkDir 'AutoHotkey64.exe'
if (-not (Test-Path $base)) {
    Write-Host 'Downloading AutoHotkey v2 base...'
    # GitHub releases, not autohotkey.com: the site blocks CI runners with a Cloudflare challenge.
    $rel   = Invoke-RestMethod 'https://api.github.com/repos/AutoHotkey/AutoHotkey/releases/latest' -Headers $ua
    $asset = $rel.assets | Where-Object { $_.name -match '^AutoHotkey_[\d.]+\.zip$' } | Select-Object -First 1
    if (-not $asset) { throw 'No portable AutoHotkey v2 zip in the latest release.' }
    $zip = Join-Path $cache 'ahk2.zip'
    Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
    Expand-Archive $zip -DestinationPath $ahkDir -Force
}

# --- Compile ---------------------------------------------------
$icon = Join-Path $root 'assets\macropad.ico'
$out = Join-Path $OutDir 'macropad.exe'
if (Test-Path $out) { Remove-Item $out -Force }
Write-Host 'Compiling...'
$p = Start-Process $a2e -ArgumentList @('/in', "`"$(Join-Path $root 'macropad.ahk')`"",
                                         '/out', "`"$out`"", '/base', "`"$base`"", '/icon', "`"$icon`"", '/silent', 'verbose') `
    -Wait -PassThru -WindowStyle Hidden
if (-not (Test-Path $out)) { throw "Ahk2Exe failed (exit $($p.ExitCode)); no exe produced." }

# --- Installer (carries macropad.exe and profiles.ini inside) ----
$ver = [regex]::Match((Get-Content (Join-Path $root 'macropad.ahk') -Raw), '(?m)^Version\s*:=\s*"([^"]+)"').Groups[1].Value
$setupSrc = Join-Path $root 'scripts\setup.build.ahk'
(Get-Content (Join-Path $root 'scripts\setup.ahk') -Raw) -replace 'Ver := "dev"   ;@VERSION', "Ver := `"$ver`"" |
    Set-Content $setupSrc -Encoding UTF8
$setupOut = Join-Path $OutDir 'macropad-setup.exe'
if (Test-Path $setupOut) { Remove-Item $setupOut -Force }
Write-Host 'Compiling the installer...'
[void](Start-Process $a2e -ArgumentList @('/in', "`"$setupSrc`"", '/out', "`"$setupOut`"", '/base', "`"$base`"", '/icon', "`"$icon`"", '/silent', 'verbose') -Wait -PassThru -WindowStyle Hidden)
Remove-Item $setupSrc -Force -ErrorAction SilentlyContinue
if (-not (Test-Path $setupOut)) { throw 'Ahk2Exe failed for the installer.' }

Copy-Item (Join-Path $root 'profiles.ini') $OutDir -Force
Copy-Item (Join-Path $root 'profiles.en.ini') $OutDir -Force
Copy-Item (Join-Path $root 'ch57x-config.yaml') $OutDir -Force
Write-Host "Built $out ($([math]::Round((Get-Item $out).Length / 1KB)) KB) and $setupOut ($([math]::Round((Get-Item $setupOut).Length / 1KB)) KB)"
