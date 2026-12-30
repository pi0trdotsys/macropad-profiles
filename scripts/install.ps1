<#
.SYNOPSIS
  Installs macropad-profiles: AutoHotkey v2 (or the compiled exe), UsbDk, the
  CH57x flashing tool, flashes the F13-F18 key map to the pad and adds autostart.

.PARAMETER InstallDir   Where the program lives. Default: %USERPROFILE%\MacroPad
.PARAMETER Exe          Use the compiled macropad.exe instead of AutoHotkey.
.PARAMETER SkipFlash    Do not install UsbDk / the flashing tool and do not flash.
.PARAMETER NoAutostart  Do not add a Startup shortcut.
.PARAMETER Force        Overwrite an existing profiles.ini.
.PARAMETER DryRun       Print what would happen, change nothing.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:USERPROFILE 'MacroPad'),
    [switch]$Exe,
    [switch]$SkipFlash,
    [switch]$NoAutostart,
    [switch]$Force,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$Repo     = 'pi0trdotsys/macropad-profiles'
$Here     = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent $Here
$ToolsDir = Join-Path $InstallDir 'tools'
$Ua       = @{ 'User-Agent' = 'macropad-profiles-installer' }

function Step([string]$m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Info([string]$m) { Write-Host "    $m" }
function Warn([string]$m) { Write-Host "    ! $m" -ForegroundColor Yellow }
function Act([string]$desc, [scriptblock]$do) {
    if ($DryRun) { Write-Host "    [dry-run] $desc" -ForegroundColor DarkGray } else { & $do }
}

function Find-Ahk {
    foreach ($p in @("$env:LOCALAPPDATA\Programs\AutoHotkey\v2\AutoHotkey64.exe",
                     "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe")) {
        if (Test-Path $p) { return $p }
    }
    return $null
}

function Get-RepoFile([string]$name, [string]$dest) {
    foreach ($dir in @($RepoRoot, (Join-Path $RepoRoot 'dist'), (Join-Path $RepoRoot 'assets'), $Here)) {
        $src = Join-Path $dir $name
        if (Test-Path $src) { Copy-Item $src $dest -Force; return }
    }
    Invoke-WebRequest "https://github.com/$Repo/releases/latest/download/$name" -OutFile $dest -UseBasicParsing
}

function Test-PadPresent {
    $found = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
        Where-Object { $_.InstanceId -match '^USB\\VID_1189&PID_(8890|8840|8842)\\' }
    return [bool]$found
}

# ------------------------------------------------------------
Step 'Checking environment'
if ($env:OS -ne 'Windows_NT') { throw 'This installer is for Windows only.' }
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget not found. Install "App Installer" from the Microsoft Store and run again.'
}
Info "Install dir: $InstallDir"
if ($DryRun) { Info 'Dry run: nothing will be changed.' }

$restartNeeded = $false

# ------------------------------------------------------------
if (-not $Exe) {
    Step 'AutoHotkey v2'
    if (Find-Ahk) {
        Info 'Already installed.'
    } else {
        Act 'winget install AutoHotkey.AutoHotkey' {
            winget install --id AutoHotkey.AutoHotkey --exact --source winget `
                --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) { throw 'AutoHotkey install failed.' }
        }
    }
}

# ------------------------------------------------------------
if (-not $SkipFlash) {
    Step 'UsbDk (the flashing tool talks to the pad through it)'
    if (Get-Service -Name UsbDk -ErrorAction SilentlyContinue) {
        Info 'Already installed.'
    } else {
        Act 'winget install daynix.UsbDk (needs admin approval)' {
            winget install --id daynix.UsbDk --exact --source winget `
                --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -ne 0) { throw 'UsbDk install failed.' }
        }
        $restartNeeded = $true
    }
}

# ------------------------------------------------------------
Step 'Copying program files'
Act "create $InstallDir" { New-Item -ItemType Directory -Force $InstallDir | Out-Null }
$program = if ($Exe) { 'macropad.exe' } else { 'macropad.ahk' }
Act "install $program" { Get-RepoFile $program (Join-Path $InstallDir $program) }
$ini = Join-Path $InstallDir 'profiles.ini'
if ((Test-Path $ini) -and -not $Force) {
    Info 'profiles.ini exists, keeping yours (use -Force to overwrite).'
} else {
    # the same profiles with Polish names on a Polish Windows and English names on any other
    $defaults = if ((Get-UICulture).TwoLetterISOLanguageName -eq 'pl') { 'profiles.ini' } else { 'profiles.en.ini' }
    Act 'install profiles.ini' {
        try { Get-RepoFile $defaults $ini }
        catch { Get-RepoFile 'profiles.ini' $ini }    # a release from before profiles.en.ini
    }
}
Act 'install ch57x-config.yaml' { Get-RepoFile 'ch57x-config.yaml' (Join-Path $InstallDir 'ch57x-config.yaml') }
if (-not $Exe) {
    Act 'install the icon' {
        New-Item -ItemType Directory -Force (Join-Path $InstallDir 'assets') | Out-Null
        try { Get-RepoFile 'macropad.ico' (Join-Path $InstallDir 'assets\macropad.ico') } catch { Info 'no icon in this release, skipping.' }
    }
}

# ------------------------------------------------------------
if (-not $SkipFlash) {
    Step 'Flashing tool (kriomant/ch57x-keyboard-tool)'
    $tool = Join-Path $ToolsDir 'ch57x-keyboard-tool.exe'
    if (Test-Path $tool) {
        Info 'Already downloaded.'
    } else {
        Act 'download the latest Windows release and unpack it' {
            $rel   = Invoke-RestMethod 'https://api.github.com/repos/kriomant/ch57x-keyboard-tool/releases/latest' -Headers $Ua
            $asset = $rel.assets | Where-Object { $_.name -like '*windows-msvc.zip' } | Select-Object -First 1
            if (-not $asset) { throw 'No Windows build found in the latest release.' }
            New-Item -ItemType Directory -Force $ToolsDir | Out-Null
            $zip = Join-Path $ToolsDir 'tool.zip'
            Invoke-WebRequest $asset.browser_download_url -OutFile $zip -UseBasicParsing
            Expand-Archive $zip -DestinationPath $ToolsDir -Force
            Remove-Item $zip
        }
    }

    Step 'Flashing the pad'
    if ($restartNeeded) {
        Warn 'UsbDk was just installed. Restart Windows, then run this script again.'
        Warn 'Everything else is already set up; the next run only flashes the pad.'
    } elseif (-not (Test-PadPresent) -and -not $DryRun) {
        Warn 'Pad (USB 1189:8890 / 8840 / 8842) not found. Plug it in (data cable) and run again.'
    } else {
        Act 'upload ch57x-config.yaml to the pad (25 s time limit)' {
            $cfg = Join-Path $InstallDir 'ch57x-config.yaml'
            $out = Join-Path $env:TEMP 'macropad-flash-out.txt'
            $err = Join-Path $env:TEMP 'macropad-flash-err.txt'
            $p = Start-Process $tool -ArgumentList 'upload' -RedirectStandardInput $cfg `
                -RedirectStandardOutput $out -RedirectStandardError $err -PassThru -WindowStyle Hidden
            if (-not $p.WaitForExit(25000)) {
                try { Stop-Process -Id $p.Id -Force } catch { }
                Warn 'The flashing tool hung. Unplug and replug the pad (or restart) and run again.'
                Warn 'The tool uses UsbDk, so Zadig / WinUSB is not needed.'
            } elseif ($p.ExitCode -ne 0) {
                Warn ((Get-Content $err -Raw) -replace '\s+$', '')
                Warn 'Flash failed. See "Troubleshooting" in the README.'
            } else {
                Info 'Pad flashed.'
            }
        }
    }
}

# ------------------------------------------------------------
if (-not $NoAutostart) {
    Step 'Autostart'
    Act 'add MacroPad.lnk to the Startup folder' {
        $target = if ($Exe) { Join-Path $InstallDir 'macropad.exe' } else { Find-Ahk }
        $args_  = if ($Exe) { '' } else { '"' + (Join-Path $InstallDir 'macropad.ahk') + '"' }
        $lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'MacroPad.lnk'
        $s = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
        $s.TargetPath = $target
        $s.Arguments = $args_
        $s.WorkingDirectory = $InstallDir
        $ico = Join-Path $InstallDir 'assets\macropad.ico'
        if (-not $Exe -and (Test-Path $ico)) { $s.IconLocation = $ico }
        $s.Save()
    }
}

Step 'Starting MacroPad'
Act 'launch the program' {
    if ($Exe) { Start-Process (Join-Path $InstallDir 'macropad.exe') -WorkingDirectory $InstallDir }
    else { Start-Process (Find-Ahk) -ArgumentList ('"' + (Join-Path $InstallDir 'macropad.ahk') + '"') -WorkingDirectory $InstallDir }
}

Write-Host "`nDone." -ForegroundColor Green
Write-Host "  Profiles: $ini (changes are picked up automatically)"
Write-Host "  Health check: powershell -File `"$Here\doctor.ps1`""
