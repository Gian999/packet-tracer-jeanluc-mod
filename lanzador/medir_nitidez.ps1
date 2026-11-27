<#
  medir_nitidez.ps1 - lanza Packet Tracer a varias escalas y mide la nitidez de tres zonas (barra, etiquetas del espacio de trabajo
  y paleta inferior). Métrica: varianza del laplaciano dividida por la varianza de la luminancia (independiente del contraste y casi
  del tamaño del contenido). Más alto = bordes más definidos. Guarda una captura por escala en ..\capturas\escala_<x>.png
  Uso: powershell -ExecutionPolicy Bypass -File medir_nitidez.ps1 [-Escalas 0.8,0.9,1.0]
#>
param([double[]]$Escalas = @(0.8, 0.9, 1.0))
Add-Type -AssemblyName System.Drawing
$raiz = Split-Path $PSScriptRoot -Parent
$test = Join-Path $raiz 'suavizador\WheelTest.exe'

function Sharp([Drawing.Bitmap]$src, [Drawing.Rectangle]$r) {
  $b = $src.Clone($r, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $d = $b.LockBits((New-Object Drawing.Rectangle 0,0,$b.Width,$b.Height), 'ReadOnly', 'Format32bppArgb')
  $n = $d.Stride * $b.Height; $buf = New-Object byte[] $n; [Runtime.InteropServices.Marshal]::Copy($d.Scan0, $buf, 0, $n); $b.UnlockBits($d)
  $w = $b.Width; $h = $b.Height; $s = $d.Stride; $b.Dispose()
  $lum = New-Object 'double[]' ($w*$h)
  for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { $o = $y*$s + $x*4; $lum[$y*$w+$x] = 0.299*$buf[$o+2] + 0.587*$buf[$o+1] + 0.114*$buf[$o] } }
  $sum = 0.0; $sum2 = 0.0; $ls = 0.0; $ls2 = 0.0; $c = 0
  for ($y = 1; $y -lt $h-1; $y++) { for ($x = 1; $x -lt $w-1; $x++) {
    $i = $y*$w + $x; $v = $lum[$i]
    $lap = 4*$v - $lum[$i-1] - $lum[$i+1] - $lum[$i-$w] - $lum[$i+$w]
    $sum += $v; $sum2 += $v*$v; $ls += $lap; $ls2 += $lap*$lap; $c++ } }
  $varL = $sum2/$c - ($sum/$c)*($sum/$c); $varLap = $ls2/$c - ($ls/$c)*($ls/$c)
  if ($varL -lt 1) { return 0 }
  [Math]::Round($varLap / $varL, 3)
}

$res = @()
foreach ($e in $Escalas) {
  & powershell -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'LanzarPT.ps1') -Reiniciar -Escala $e -SinTooltips | Out-Null
  Start-Sleep -Seconds 32
  & $test wheel 0 0 960 600 | Out-Null; Start-Sleep -Milliseconds 700      # PT al frente
  $scr = New-Object Drawing.Bitmap 1920,1080
  $g = [Drawing.Graphics]::FromImage($scr); $g.CopyFromScreen(0,0,0,0,$scr.Size); $g.Dispose()
  $file = Join-Path $raiz ("capturas\escala_{0}.png" -f ([string]$e).Replace(',','.')); $scr.Save($file)
  # zonas en fracciones de pantalla (PT va maximizado)
  $zones = [ordered]@{
    'barra de herramientas'   = (New-Object Drawing.Rectangle 20,55,700,50)
    'etiquetas del espacio'   = (New-Object Drawing.Rectangle 40,380,420,160)
    'paleta inferior (iconos)'= (New-Object Drawing.Rectangle 0,860,700,160)
  }
  $row = [ordered]@{ escala = $e }
  foreach ($k in $zones.Keys) { $row[$k] = Sharp $scr $zones[$k] }
  $scr.Dispose(); $res += [pscustomobject]$row
}
$res | Format-Table -AutoSize | Out-String
