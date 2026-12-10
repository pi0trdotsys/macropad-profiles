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
    $zip = Join-Path $cache 'ahk2.zip'
    Invoke-WebRequest 'https://www.autohotkey.com/download/ahk-v2.zip' -OutFile $zip -UseBasicParsing
    Expand-Archive $zip -DestinationPath $ahkDir -Force
}

# --- Compile ---------------------------------------------------
$out = Join-Path $OutDir 'macropad.exe'
if (Test-Path $out) { Remove-Item $out -Force }
Write-Host 'Compiling...'
$p = Start-Process $a2e -ArgumentList @('/in', "`"$(Join-Path $root 'macropad.ahk')`"",
                                         '/out', "`"$out`"", '/base', "`"$base`"", '/silent', 'verbose') `
    -Wait -PassThru -WindowStyle Hidden
if (-not (Test-Path $out)) { throw "Ahk2Exe failed (exit $($p.ExitCode)); no exe produced." }

Copy-Item (Join-Path $root 'profiles.ini') $OutDir -Force
Copy-Item (Join-Path $root 'ch57x-config.yaml') $OutDir -Force
Write-Host "Built $out ($([math]::Round((Get-Item $out).Length / 1KB)) KB)"
