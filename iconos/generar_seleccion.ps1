<#
  generar_seleccion.ps1 - rehace SOLO el estado "seleccionado" (_on) de las categorías y subcategorías de la paleta inferior.
  Conserva el dibujo ORIGINAL de Packet Tracer (art_backup\ComponentBox\groupN.png / subgroupN.png) y le pone debajo un resalte
  redondeado y suave en vez del cuadro celeste con borde negro grueso.
  Salida: nuevo\ComponentBox\<nombre>_on.png (128x128 con transparencia). No se toca nada más de la paleta.
#>
Add-Type -AssemblyName System.Drawing
$bk  = Join-Path $PSScriptRoot 'art_backup\ComponentBox'
$out = Join-Path $PSScriptRoot 'nuevo\ComponentBox'
New-Item -ItemType Directory -Force $out | Out-Null
function RoundRect($x,$y,$w,$h,$r){ $p = New-Object Drawing.Drawing2D.GraphicsPath; $d = $r*2
  $p.AddArc($x,$y,$d,$d,180,90); $p.AddArc($x+$w-$d,$y,$d,$d,270,90); $p.AddArc($x+$w-$d,$y+$h-$d,$d,$d,0,90); $p.AddArc($x,$y+$h-$d,$d,$d,90,90); $p.CloseFigure(); $p }
$n = 0
$nombres = (0..5 | ForEach-Object { "group$_" }) + (0..17 | ForEach-Object { "subgroup$_" })
foreach ($nom in $nombres) {
  $src = Join-Path $bk "$nom.png"; $dst = Join-Path $out "${nom}_on.png"
  if (-not (Test-Path $src) -or -not (Test-Path (Join-Path $bk "${nom}_on.png"))) { continue }
  $glifo = [Drawing.Image]::FromFile($src)
  $bmp = New-Object Drawing.Bitmap 128,128,([Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.Clear([Drawing.Color]::Transparent)
  $path = RoundRect 3 3 122 122 20
  $fill = New-Object Drawing.Drawing2D.LinearGradientBrush((New-Object Drawing.Point 0,0),(New-Object Drawing.Point 0,128),[Drawing.Color]::FromArgb(255,226,246,252),[Drawing.Color]::FromArgb(255,190,232,245))
  $g.FillPath($fill,$path)
  # el glifo original trae fondo blanco opaco: se recorta al contorno y el blanco se vuelve transparente para ver el celeste
  $inner = RoundRect 4 4 120 120 19
  $g.SetClip($inner)
  $ia = New-Object Drawing.Imaging.ImageAttributes
  $ia.SetColorKey([Drawing.Color]::FromArgb(238,238,238),[Drawing.Color]::FromArgb(255,255,255))
  $g.DrawImage($glifo,(New-Object Drawing.Rectangle 8,8,112,112),0,0,$glifo.Width,$glifo.Height,[Drawing.GraphicsUnit]::Pixel,$ia)
  $g.ResetClip()
  $pen = New-Object Drawing.Pen ([Drawing.Color]::FromArgb(255,10,123,155)),3.2; $g.DrawPath($pen,$path)      # borde al final, nunca queda tapado
  $g.Dispose(); $bmp.Save($dst, [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose(); $glifo.Dispose(); $n++
}
"Generados $n estados _on en $out"
