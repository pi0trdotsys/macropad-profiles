<#
.SYNOPSIS  Writes "now playing" info (title, artist, position, duration, state) of the current Windows media session
           to a small text file, twice a second. Started and stopped by macropad.ahk; needs Windows PowerShell 5.1.
#>
param(
    [Parameter(Mandatory)][string]$Out,
    [int]$Parent = 0
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Await($op, $type) {
    $t = $asTask.MakeGenericMethod($type).Invoke($null, @($op))
    [void]$t.Wait(5000)
    $t.Result
}
$null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
$null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties, Windows.Media.Control, ContentType = WindowsRuntime]
$mgrType = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]
$propType = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties]
$mgr = Await ($mgrType::RequestAsync()) $mgrType
$utf8 = New-Object System.Text.UTF8Encoding $false
$tmp = "$Out.tmp"

function Clean([string]$s) { ($s -replace '[\r\n]+', ' ').Trim() }

$lastKey = ''      # session + duration: the (costly) media properties are only re-read when this changes
$props = $null
$n = 0
while ($true) {
    if ($Parent -gt 0 -and -not (Get-Process -Id $Parent -ErrorAction SilentlyContinue)) { break }
    $lines = @('state=none')
    try {
        $s = $mgr.GetCurrentSession()
        if ($s) {
            $pb = $s.GetPlaybackInfo()
            $state = $pb.PlaybackStatus.ToString()          # Playing, Paused, Stopped, ...
            $tl = $s.GetTimelineProperties()
            $dur = ($tl.EndTime - $tl.StartTime).TotalSeconds
            $n++
            $key = "$($s.SourceAppUserModelId)|$([math]::Round($dur, 0))"
            if ($key -ne $lastKey -or $n % 8 -eq 0 -or -not $props) {
                $props = Await ($s.TryGetMediaPropertiesAsync()) $propType
                $lastKey = $key
            }
            $pos = ($tl.Position - $tl.StartTime).TotalSeconds
            if ($state -eq 'Playing') { $pos += ([DateTimeOffset]::Now - $tl.LastUpdatedTime).TotalSeconds }
            if ($dur -gt 0 -and $pos -gt $dur) { $pos = $dur }
            if ($pos -lt 0) { $pos = 0 }
            $lines = @(
                "state=$state",
                "title=$(Clean $props.Title)",
                "artist=$(Clean $props.Artist)",
                "pos=$([math]::Round($pos, 1).ToString([Globalization.CultureInfo]::InvariantCulture))",
                "dur=$([math]::Round($dur, 1).ToString([Globalization.CultureInfo]::InvariantCulture))",
                "app=$($s.SourceAppUserModelId)"
            )
        }
    } catch { $lines = @('state=none') }
    [IO.File]::WriteAllLines($tmp, $lines, $utf8)
    Move-Item -Force $tmp $Out
    # 1 s while the HUD is in use (the program touches "<Out>.active"), 4 s otherwise to stay cheap
    $act = Get-Item "$Out.active" -ErrorAction SilentlyContinue
    if ($act -and ((Get-Date) - $act.LastWriteTime).TotalSeconds -lt 8) { Start-Sleep -Milliseconds 1000 } else { Start-Sleep -Milliseconds 4000 }
}
