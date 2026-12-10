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

$null = [Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]
$streamType = [Windows.Storage.Streams.IRandomAccessStreamWithContentType]
$null = [Windows.Storage.Streams.IInputStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
$asStream = [System.IO.WindowsRuntimeStreamExtensions].GetMethod('AsStreamForRead', [Type[]]@([Windows.Storage.Streams.IInputStream]))
$artTmp = "$Out.art.tmp"
$artKey = ''; $artHas = $false; $artTries = 0; $artVer = 0; $artCur = 0

# the cover of the current track, written next to the state file ("art=<n>" says which version is current)
function Save-Art($props) {
    try {
        $ref = $props.Thumbnail
        if (-not $ref) { return $false }
        $st = Await ($ref.OpenReadAsync()) $streamType
        $rs = $asStream.Invoke($null, @($st))
        $ms = New-Object System.IO.MemoryStream
        $rs.CopyTo($ms); $rs.Dispose()
        if ($ms.Length -lt 100) { return $false }
        [IO.File]::WriteAllBytes($artTmp, $ms.ToArray())
        Move-Item -Force $artTmp "$Out.art"
        return $true
    } catch { return $false }
}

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
                $tk = "$($props.Title)|$($props.Artist)"
                if ($tk -ne $artKey) { $artKey = $tk; $artHas = $false; $artTries = 0; $artCur = 0 }
                if (-not $artHas -and $artTries -lt 6) {
                    if (Save-Art $props) { $artVer++; $artCur = $artVer; $artHas = $true } else { $artTries++ }
                }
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
                "art=$artCur",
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
