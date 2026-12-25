#
#  make_icon.ps1 -- generate res\app.ico (a simple clipboard glyph).
#
#  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\make_icon.ps1
#
[CmdletBinding()]
param(
    [string]$OutFile
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $OutFile) {
    $root    = Split-Path -Parent $PSScriptRoot
    if (-not $root) { $root = (Get-Location).Path }
    $OutFile = Join-Path $root 'res\app.ico'
}

Add-Type -AssemblyName System.Drawing

function New-RoundedRectPath {
    param([int]$X, [int]$Y, [int]$W, [int]$H, [int]$R)
    $d  = $R * 2
    $x1 = $X + $W - $d
    $y1 = $Y + $H - $d
    $p  = [System.Drawing.Drawing2D.GraphicsPath]::new()
    $p.AddArc($X,  $Y,  $d, $d, 180, 90)
    $p.AddArc($x1, $Y,  $d, $d, 270, 90)
    $p.AddArc($x1, $y1, $d, $d,   0, 90)
    $p.AddArc($X,  $y1, $d, $d,  90, 90)
    $p.CloseFigure()
    return $p
}

$size = 32
$bmp  = [System.Drawing.Bitmap]::new($size, $size)
$gfx  = [System.Drawing.Graphics]::FromImage($bmp)
$gfx.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$gfx.Clear([System.Drawing.Color]::Transparent)

$bgRect = [System.Drawing.Rectangle]::new(0, 0, $size, $size)
$bgBrm  = [System.Drawing.Drawing2D.LinearGradientBrush]::new(
              $bgRect,
              [System.Drawing.Color]::FromArgb(255, 58, 116, 200),
              [System.Drawing.Color]::FromArgb(255, 22, 48, 100),
              [single]45)
$gfx.FillPath($bgBrm, (New-RoundedRectPath -X 0 -Y 0 -W $size -H $size -R 6))

$paper = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255, 245, 247, 250))
$gfx.FillPath($paper, (New-RoundedRectPath -X 8 -Y 7 -W 16 -H 19 -R 2))

$linePen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255, 150, 162, 178), [single]1.4)
$gfx.DrawLine($linePen, 11, 13, 21, 13)
$gfx.DrawLine($linePen, 11, 17, 21, 17)
$gfx.DrawLine($linePen, 11, 21, 18, 21)

$clip = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(255, 210, 216, 224))
$gfx.FillPath($clip, (New-RoundedRectPath -X 12 -Y 4 -W 8 -H 6 -R 2))

$gfx.Dispose()

$handle = $bmp.GetHicon()
$icon   = [System.Drawing.Icon]::FromHandle($handle)
$stream = [System.IO.File]::Create($OutFile)
$icon.Save($stream)
$stream.Dispose()
$icon.Dispose()
$bmp.Dispose()

Write-Host ("[icon] written {0} ({1} bytes)" -f $OutFile, (Get-Item $OutFile).Length)
