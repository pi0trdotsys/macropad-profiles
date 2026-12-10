<#
.SYNOPSIS  Renders the HUD for a fixed set of cases and compares each PNG with tests/golden/*.png.
.EXAMPLE   .\render-check.ps1 -Exe .\dist\macropad.exe              compare (exit 1 on a visible change)
           .\render-check.ps1 -Exe .\dist\macropad.exe -Update      write new golden images
The tolerance absorbs anti-aliasing only. The renders are left in -OutDir so CI can upload them.
#>
param(
    [Parameter(Mandatory)][string]$Exe,
    [string]$Golden = (Join-Path $PSScriptRoot '..\tests\golden'),
    [string]$OutDir = (Join-Path ([IO.Path]::GetTempPath()) 'macropad-render'),
    [switch]$Update,
    [double]$MaxMeanDiff = 1.5,      # mean absolute channel difference, 0-255
    [double]$MaxChangedPct = 1.0     # share of pixels that differ by more than 40
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$cases = @(
    @{ n = 'media';       a = @('Media', '-', '-', 'dark') },
    @{ n = 'media-key';   a = @('Media', '-', 'K2', 'dark') },
    @{ n = 'media-light'; a = @('Media', '-', 'K1', 'light') },
    @{ n = 'media-glass'; a = @('Media', '-', '-', 'glass') },
    @{ n = 'claude';      a = @('Claude Code', '-', '-', 'dark') },
    @{ n = 'meetings';    a = @('Spotkania', '-', '-', 'dark') },
    @{ n = 'compact';     a = @('Media', '-', '-', 'compact') }
)
[void](New-Item -ItemType Directory -Force $OutDir)
[void](New-Item -ItemType Directory -Force $Golden)

Add-Type -TypeDefinition @'
public static class PixDiff {
    public static void Compare(byte[] a, byte[] b, out double mean, out double changedPct) {
        long sum = 0; long changed = 0; int px = a.Length / 4;
        for (int i = 0; i < a.Length; i += 4) {
            int m = 0;
            for (int c = 0; c < 3; c++) { int d = System.Math.Abs(a[i + c] - b[i + c]); sum += d; if (d > m) m = d; }
            if (m > 40) changed++;
        }
        mean = (double)sum / (px * 3.0); changedPct = 100.0 * changed / px;
    }
}
'@

function Read-Pixels($path) {
    $bmp = [Drawing.Bitmap]::FromFile($path)
    try {
        $r = [Drawing.Rectangle]::new(0, 0, $bmp.Width, $bmp.Height)
        $d = $bmp.LockBits($r, 'ReadOnly', 'Format32bppArgb')
        $bytes = New-Object byte[] ($d.Stride * $d.Height)
        [Runtime.InteropServices.Marshal]::Copy($d.Scan0, $bytes, 0, $bytes.Length)
        $bmp.UnlockBits($d)
        return @{ w = $bmp.Width; h = $bmp.Height; b = $bytes }
    } finally { $bmp.Dispose() }
}

$fail = 0
foreach ($c in $cases) {
    $out = Join-Path $OutDir "$($c.n).png"
    if (Test-Path $out) { [IO.File]::Delete($out) }
    $argv = @('--render', ('"' + $c.a[0] + '"'), $c.a[1], ('"' + $out + '"'), $c.a[2], $c.a[3])
    $p = Start-Process $Exe -ArgumentList $argv -PassThru
    if (-not $p.WaitForExit(30000)) { $p.Kill(); Write-Host "FAIL $($c.n): render hung"; $fail++; continue }
    if (-not (Test-Path $out)) { Write-Host "FAIL $($c.n): no image (exit $($p.ExitCode))"; $fail++; continue }
    $gold = Join-Path $Golden "$($c.n).png"
    if ($Update -or -not (Test-Path $gold)) { Copy-Item $out $gold -Force; Write-Host "WROTE $($c.n)"; continue }
    $x = Read-Pixels $out; $y = Read-Pixels $gold
    if ($x.w -ne $y.w -or $x.h -ne $y.h) { Write-Host "FAIL $($c.n): size $($x.w)x$($x.h) vs golden $($y.w)x$($y.h)"; $fail++; continue }
    $mean = 0.0; $pct = 0.0
    [PixDiff]::Compare($x.b, $y.b, [ref]$mean, [ref]$pct)
    $ok = ($mean -le $MaxMeanDiff -and $pct -le $MaxChangedPct)
    Write-Host ("{0,-5} {1,-12} mean {2:N2}  changed {3:N2}%" -f ($(if ($ok) { 'ok' } else { 'FAIL' })), $c.n, $mean, $pct)
    if (-not $ok) { $fail++ }
}
if ($fail) { Write-Host "$fail render case(s) differ. Renders are in $OutDir; if the change is intended run with -Update."; exit 1 }
