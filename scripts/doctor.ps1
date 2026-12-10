<#
.SYNOPSIS
  Health check for macropad-profiles: pad, drivers, UsbDk, AutoHotkey, daemon, config.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = (Join-Path $env:USERPROFILE 'MacroPad')
)

$script:Fails = 0
function Ok([string]$m)   { Write-Host "  [ OK ] $m" -ForegroundColor Green }
function Note([string]$m) { Write-Host "  [ -- ] $m" -ForegroundColor DarkGray }
function Bad([string]$m)  { Write-Host "  [WARN] $m" -ForegroundColor Yellow; $script:Fails++ }

$KnownPads = @{
    '8890' = '3 keys + knob (CH552)'
    '8840' = 'CH57x family (8840)'
    '8842' = 'CH57x family (8842)'
}

Write-Host "`nmacropad-profiles doctor`n" -ForegroundColor Cyan

# --- Pad -------------------------------------------------------
Write-Host 'Pad'
$devices = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
    Where-Object { $_.InstanceId -match '^USB\\VID_1189&PID_(8890|8840|8842)' }
$top = $devices | Where-Object { $_.InstanceId -notmatch '&MI_' }
if (-not $top) {
    Bad 'No pad found (USB 1189:8890 / 8840 / 8842). Check the cable (it must carry data) and the port.'
} else {
    foreach ($t in $top) {
        $pid_ = ([regex]::Match($t.InstanceId, 'PID_([0-9A-F]{4})')).Groups[1].Value
        Ok "Found USB 1189:$pid_  $($KnownPads[$pid_])"
    }
    $ifaces = $devices | Where-Object { $_.InstanceId -match '&MI_' }
    foreach ($i in $ifaces) {
        $svc = (Get-PnpDeviceProperty -InstanceId $i.InstanceId -KeyName 'DEVPKEY_Device_Service' -ErrorAction SilentlyContinue).Data
        $mi  = ([regex]::Match($i.InstanceId, 'MI_(\d\d)')).Groups[1].Value
        if ($svc -match 'WinUSB|libusb') {
            Note "Interface $mi driver: $svc (not needed; the flashing tool uses UsbDk. Reset it in Device Manager if flashing misbehaves)"
        } else {
            Note "Interface $mi driver: $svc"
        }
    }
}

# --- Flashing prerequisites ------------------------------------
Write-Host "`nFlashing"
$usbdk = Get-Service -Name UsbDk -ErrorAction SilentlyContinue
if ($usbdk -and $usbdk.Status -eq 'Running') { Ok 'UsbDk is running' }
elseif ($usbdk) { Bad "UsbDk is installed but $($usbdk.Status). Restart Windows." }
else { Bad 'UsbDk is not installed (needed only for flashing): winget install daynix.UsbDk' }

$tool = Join-Path $InstallDir 'tools\ch57x-keyboard-tool.exe'
if (Test-Path $tool) { Ok 'ch57x-keyboard-tool present' } else { Note "ch57x-keyboard-tool not in $InstallDir\tools (only needed to flash)" }

# --- Runtime ---------------------------------------------------
Write-Host "`nRuntime"
$ahk = @("$env:LOCALAPPDATA\Programs\AutoHotkey\v2\AutoHotkey64.exe",
         "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
$exe = Join-Path $InstallDir 'macropad.exe'
$scr = Join-Path $InstallDir 'macropad.ahk'
if (Test-Path $exe) { Ok 'macropad.exe found' }
elseif ((Test-Path $scr) -and $ahk) { Ok 'macropad.ahk + AutoHotkey v2 found' }
elseif (Test-Path $scr) { Bad 'macropad.ahk found but AutoHotkey v2 is missing: winget install AutoHotkey.AutoHotkey' }
else { Bad "No macropad.ahk / macropad.exe in $InstallDir" }

$procs = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^(AutoHotkey64|macropad)\.exe$' -and $_.CommandLine -match 'macropad' })
if ($procs.Count -eq 1) { Ok "Daemon running (pid $($procs[0].ProcessId))" }
elseif ($procs.Count -eq 0) { Bad 'Daemon is not running. Start macropad.ahk / macropad.exe.' }
else { Bad "$($procs.Count) copies of the daemon are running; they fight over F13-F18. Close all but one." }

$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'MacroPad.lnk'
if (Test-Path $lnk) { Ok 'Autostart shortcut present' } else { Note 'No autostart shortcut' }

# --- Config ----------------------------------------------------
Write-Host "`nConfig"
$ini = Join-Path $InstallDir 'profiles.ini'
if (-not (Test-Path $ini)) {
    Bad "profiles.ini not found in $InstallDir"
} else {
    $runner = if (Test-Path $exe) { $exe } elseif ($ahk -and (Test-Path $scr)) { $ahk } else { $null }
    if ($runner) {
        $argList = if ($runner -eq $exe) { @('--selftest') } else { @("`"$scr`"", '--selftest') }
        $o = Join-Path $env:TEMP 'macropad-doctor-out.txt'
        $e = Join-Path $env:TEMP 'macropad-doctor-err.txt'
        $p = Start-Process $runner -ArgumentList $argList -RedirectStandardOutput $o -RedirectStandardError $e -PassThru -WindowStyle Hidden
        if (-not $p.WaitForExit(15000)) {
            try { Stop-Process -Id $p.Id -Force } catch { }
            Bad 'Config check timed out.'
        } elseif ($p.ExitCode -eq 0) {
            Ok ((Get-Content $o -Raw).Trim())
        } else {
            Bad 'profiles.ini has problems:'
            (Get-Content $e -Raw) -split "`n" | Where-Object { $_.Trim() } | ForEach-Object { Write-Host "         $_" -ForegroundColor Yellow }
        }
    } else {
        Note 'Cannot validate profiles.ini without AutoHotkey or macropad.exe'
    }
}

Write-Host ''
if ($script:Fails -eq 0) { Write-Host 'All good.' -ForegroundColor Green }
else { Write-Host "$($script:Fails) thing(s) need attention." -ForegroundColor Yellow }
exit ([int]($script:Fails -gt 0))
