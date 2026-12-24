<#
.SYNOPSIS  Renders the panel pictures used in README.md (English) and README.pl.md (Polish).
.EXAMPLE   .\render-docs.ps1 -Exe .\dist\macropad.exe -OutDir docs
English pictures go to OutDir\en, Polish ones to OutDir. The pill (hud-pill.png) is not made here: it needs a playing track.
#>
param(
    [Parameter(Mandatory)][string]$Exe,
    [Parameter(Mandatory)][string]$OutDir
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$sets = @(
    @{ lang = 'en'; ini = 'profiles.en.ini'; out = (Join-Path $OutDir 'en')
       shots = @(@('meetings', 'Meetings'), @('media', 'Media'), @('claude', 'Claude Code'), @('editing', 'Editing'), @('obs', 'OBS'), @('windows', 'Windows')) },
    @{ lang = 'pl'; ini = 'profiles.ini'; out = $OutDir
       shots = @(@('spotkania', 'Spotkania'), @('media', 'Media'), @('claude', 'Claude Code'), @('editor', 'Edytor'), @('obs', 'OBS'), @('windows', 'Okna')) }
)
$fail = 0
foreach ($set in $sets) {
    # a folder of its own: the program reads the profiles.ini that lies next to it
    $dir = Join-Path ([IO.Path]::GetTempPath()) "macropad-docs-$($set.lang)"
    New-Item -ItemType Directory -Force $dir, $set.out | Out-Null
    Copy-Item $Exe (Join-Path $dir 'macropad.exe') -Force
    Copy-Item (Join-Path $root $set.ini) (Join-Path $dir 'profiles.ini') -Force
    $env:MACROPAD_LANG = $set.lang
    foreach ($shot in $set.shots) {
        $png = Join-Path (Resolve-Path $set.out) "hud-$($shot[0]).png"
        $p = Start-Process (Join-Path $dir 'macropad.exe') -ArgumentList '--render', "`"$($shot[1])`"", '-', "`"$png`"" -PassThru
        if (-not $p.WaitForExit(30000)) { $p.Kill(); Write-Host "FAIL $png hung"; $fail++; continue }
        if (Test-Path $png) { Write-Host "OK   $png" } else { Write-Host "FAIL $png"; $fail++ }
    }
}
$env:MACROPAD_LANG = $null
if ($fail) { exit 1 }
