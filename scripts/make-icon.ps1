<#
.SYNOPSIS  Draws the app icon (the pad: a knob above three keys) and writes assets\macropad.ico.
The result is committed, so this only needs to run after a design change.
#>
param(
    [string]$Out = (Join-Path $PSScriptRoot '..\assets\macropad.ico'),
    [string]$Preview          # optional PNG with every size side by side, to look at
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function RoundPath([single]$x, [single]$y, [single]$w, [single]$h, [single]$r) {
    $p = [Drawing.Drawing2D.GraphicsPath]::new()
    $d = 2 * $r
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}
function Color($a, $hex) { [Drawing.Color]::FromArgb($a, [Drawing.ColorTranslator]::FromHtml($hex)) }
function Gradient([single]$y, [single]$h, $top, $bottom) {
    [Drawing.Drawing2D.LinearGradientBrush]::new(
        [Drawing.PointF]::new(0, $y - 1), [Drawing.PointF]::new(0, $y + $h + 1), $top, $bottom)
}

# everything is laid out on a 256 grid; small sizes get a bolder, simpler drawing
function Draw-Icon([int]$size) {
    $bmp = [Drawing.Bitmap]::new($size, $size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.PixelOffsetMode = 'HighQuality'
    $g.ScaleTransform($size / 256.0, $size / 256.0)
    $small = $size -le 24

    $m = if ($small) { 0 } else { 8 }
    $tile = RoundPath $m $m (256 - 2 * $m) (256 - 2 * $m) 58
    $g.FillPath((Gradient $m (256 - 2 * $m) (Color 255 '#2A3345') (Color 255 '#0D1117')), $tile)
    if (-not $small) { $g.DrawPath([Drawing.Pen]::new((Color 70 '#FFFFFF'), 3), $tile) }

    # knob: open ring like the volume arc, solid cap, pointer dot
    if ($small) { $cx = 128; $cy = 90; $ring = 62; $rw = 30; $cap = 0 }
    else        { $cx = 128; $cy = 98; $ring = 58; $rw = 17; $cap = 36 }
    $track = [Drawing.Pen]::new((Color 55 '#FFFFFF'), $rw)
    $arc = [Drawing.Pen]::new((Color 255 '#58A6FF'), $rw)
    foreach ($pen in $track, $arc) { $pen.StartCap = 'Round'; $pen.EndCap = 'Round' }
    $g.DrawArc($track, $cx - $ring, $cy - $ring, 2 * $ring, 2 * $ring, 135, 270)
    $g.DrawArc($arc, $cx - $ring, $cy - $ring, 2 * $ring, 2 * $ring, 135, 200)
    if ($cap) {
        $g.FillEllipse((Gradient ($cy - $cap) (2 * $cap) (Color 255 '#F0F4FA') (Color 255 '#B8C2D0')), $cx - $cap, $cy - $cap, 2 * $cap, 2 * $cap)
        $g.FillEllipse([Drawing.SolidBrush]::new((Color 255 '#1F6FEB')), $cx + 8, $cy - 25, 15, 15)
    } else {
        $g.FillEllipse([Drawing.SolidBrush]::new((Color 255 '#F0F4FA')), $cx - 22, $cy - 22, 44, 44)
    }

    # three keys, the middle one pressed (accent)
    if ($small) { $kw = 62; $kh = 56; $ky = 176; $xs = 25, 97, 169; $kr = 14 }
    else        { $kw = 56; $kh = 50; $ky = 174; $xs = 32, 100, 168; $kr = 14 }
    for ($i = 0; $i -lt 3; $i++) {
        $key = RoundPath $xs[$i] $ky $kw $kh $kr
        if (-not $small) { $g.FillPath([Drawing.SolidBrush]::new((Color 90 '#000000')), (RoundPath $xs[$i] ($ky + 7) $kw $kh $kr)) }
        $brush = if ($i -eq 1) { Gradient $ky $kh (Color 255 '#79BBFF') (Color 255 '#2F81F7') }
                 else          { Gradient $ky $kh (Color 255 '#F0F4FA') (Color 255 '#AEB9C8') }
        $g.FillPath($brush, $key)
    }
    $g.Dispose()
    return $bmp
}

# .ico: 32-bit bitmaps for the small sizes, PNG for 256
function Entry([Drawing.Bitmap]$bmp) {
    $s = $bmp.Width
    $ms = [IO.MemoryStream]::new()
    if ($s -ge 256) { $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png); return , $ms.ToArray() }
    $w = [IO.BinaryWriter]::new($ms)
    $w.Write([int]40); $w.Write([int]$s); $w.Write([int](2 * $s)); $w.Write([int16]1); $w.Write([int16]32)
    $w.Write([int]0); $w.Write([int]0); $w.Write([int]0); $w.Write([int]0); $w.Write([int]0); $w.Write([int]0)
    for ($y = $s - 1; $y -ge 0; $y--) {
        for ($x = 0; $x -lt $s; $x++) { $c = $bmp.GetPixel($x, $y); $w.Write([byte[]]($c.B, $c.G, $c.R, $c.A)) }
    }
    $maskRow = [int]([Math]::Floor(($s + 31) / 32)) * 4
    $w.Write([byte[]]::new($maskRow * $s))
    $w.Flush()
    return , $ms.ToArray()
}

$sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256
$bitmaps = foreach ($s in $sizes) { Draw-Icon $s }
$entries = foreach ($b in $bitmaps) { , (Entry $b) }

[void](New-Item -ItemType Directory -Force (Split-Path -Parent $Out))
$fs = [IO.MemoryStream]::new()
$w = [IO.BinaryWriter]::new($fs)
$w.Write([int16]0); $w.Write([int16]1); $w.Write([int16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $dim = [byte]($sizes[$i] % 256)
    $w.Write($dim); $w.Write($dim); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([int16]1); $w.Write([int16]32); $w.Write([int]$entries[$i].Length); $w.Write([int]$offset)
    $offset += $entries[$i].Length
}
foreach ($e in $entries) { $w.Write([byte[]]$e) }
$w.Flush()
[IO.File]::WriteAllBytes([IO.Path]::GetFullPath($Out), $fs.ToArray())
Write-Host "Wrote $Out ($($fs.Length) bytes, $($sizes.Count) sizes)"

if ($Preview) {
    $sheet = [Drawing.Bitmap]::new(760, 300)
    $g = [Drawing.Graphics]::FromImage($sheet)
    $g.Clear((Color 255 '#202020'))
    $g.FillRectangle([Drawing.SolidBrush]::new((Color 255 '#F3F3F3')), 0, 220, 760, 80)
    $g.DrawImageUnscaled($bitmaps[8], 10, 10)
    $x = 290
    foreach ($i in 7, 6, 5, 3, 2, 0) { $g.DrawImageUnscaled($bitmaps[$i], $x, 80); $x += $sizes[$i] + 20 }
    $x = 290
    foreach ($i in 6, 5, 3, 2, 0) { $g.DrawImageUnscaled($bitmaps[$i], $x, 228); $x += $sizes[$i] + 20 }
    $g.Dispose()
    $sheet.Save($Preview, [Drawing.Imaging.ImageFormat]::Png)
}
