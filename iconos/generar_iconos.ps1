<#
  generar_iconos.ps1 - genera el set de iconos nuevo (trazo uniforme, esquinas redondeadas) para la barra de PT.
  Cada icono se define una sola vez como trazados SVG sobre una cuadrícula de 48x48 y se emite en dos formatos:
    * .svg  (mismo nombre que el original en art\Toolbar y art\Simulation)
    * .png  64x64 con transparencia (iTB*.png y su variante _disabled)
  Salida: PT_Mejoras\iconos\nuevo\<carpeta>\...   (no toca Program Files)
  Ejecutar con:  powershell -STA -ExecutionPolicy Bypass -File generar_iconos.ps1
#>
Add-Type -AssemblyName PresentationCore, WindowsBase, System.Xaml
$out = Join-Path $PSScriptRoot 'nuevo'
$P  = '#1B3A57'   # trazo principal  (contraste 11.6:1 sobre blanco)
$A  = '#0A7B9B'   # acento           ( 4.9:1 sobre blanco)
$Dp = '#8798AA'   # principal desactivado
$Da = '#8FB0BD'   # acento desactivado

# nombre svg, nombres png, carpeta, [ [tipo, d], ... ]   tipo: p = trazo principal, a = trazo acento, f = relleno principal
$icons = @(
 @('file',            @('iTBNew'),          'Toolbar', @(@('p','M12 5h17l9 9v27a2 2 0 0 1-2 2H12a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2z'),@('a','M29 5v9h9'),@('a','M17 27h14M17 34h9'))),
 @('folder',          @('iTBOpen'),         'Toolbar', @(@('p','M5 13a3 3 0 0 1 3-3h9l4 5h19a3 3 0 0 1 3 3v17a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3z'),@('a','M5 22h38'))),
 @('save',            @('iTBSave'),         'Toolbar', @(@('p','M9 6h25l7 7v26a3 3 0 0 1-3 3H9a3 3 0 0 1-3-3V9a3 3 0 0 1 3-3z'),@('a','M15 6v10h16V6'),@('a','M14 42V28h20v14'))),
 @('print',           @('iTBPrint'),        'Toolbar', @(@('p','M13 17V6h22v11'),@('p','M13 37H9a3 3 0 0 1-3-3V20a3 3 0 0 1 3-3h30a3 3 0 0 1 3 3v14a3 3 0 0 1-3 3h-4'),@('a','M13 29h22v13H13z'))),
 @('info',            @('iTBInfo'),         'Toolbar', @(@('p','M24 6a18 18 0 1 0 0 36a18 18 0 1 0 0-36z'),@('a','M24 22v11'),@('a','M24 15v0.5'))),
 @('copy',            @('iTBCopy'),         'Toolbar', @(@('p','M17 17h21a2 2 0 0 1 2 2v21a2 2 0 0 1-2 2H17a2 2 0 0 1-2-2V19a2 2 0 0 1 2-2z'),@('a','M33 17V10a2 2 0 0 0-2-2H10a2 2 0 0 0-2 2v21a2 2 0 0 0 2 2h5'))),
 @('paste',           @('iTBPaste'),        'Toolbar', @(@('p','M14 9h-3a2 2 0 0 0-2 2v29a2 2 0 0 0 2 2h26a2 2 0 0 0 2-2V11a2 2 0 0 0-2-2h-3'),@('a','M17 5h14v8H17z'),@('a','M16 25h16M16 33h10'))),
 @('undo',            @('iTBUndo'),         'Toolbar', @(@('p','M15 20h17a8 8 0 0 1 0 16H18'),@('a','M22 10L12 20l10 10'))),
 @('redo',            @('iTBRedo'),         'Toolbar', @(@('p','M33 20H16a8 8 0 0 0 0 16h14'),@('a','M26 10l10 10-10 10'))),
 @('zoom-in',         @('iTBZoomIn'),       'Toolbar', @(@('p','M21 7a14 14 0 1 0 0 28a14 14 0 1 0 0-28z'),@('p','M31 31l11 11'),@('a','M21 14v14M14 21h14'))),
 @('zoom-out',        @('iTBZoomOut'),      'Toolbar', @(@('p','M21 7a14 14 0 1 0 0 28a14 14 0 1 0 0-28z'),@('p','M31 31l11 11'),@('a','M14 21h14'))),
 @('zoom-reset',      @('iTBZoomReset'),    'Toolbar', @(@('p','M21 7a14 14 0 1 0 0 28a14 14 0 1 0 0-28z'),@('p','M31 31l11 11'),@('a','M16 28V14h6a4 4 0 0 1 0 8h-6M22 22l5 6'))),
 @('viewport',        @(),                  'Toolbar', @(@('p','M7 11a2 2 0 0 1 2-2h30a2 2 0 0 1 2 2v26a2 2 0 0 1-2 2H9a2 2 0 0 1-2-2z'),@('a','M14 17h20v14H14z'))),
 @('select',          @(),                  'Toolbar', @(@('p','M6 16V8a2 2 0 0 1 2-2h8M26 6h8a2 2 0 0 1 2 2v6M6 28v6a2 2 0 0 0 2 2h8'),@('a','M26 24l16 6-7 3-3 7z'))),
 @('inspect',         @(),                  'Toolbar', @(@('p','M21 7a14 14 0 1 0 0 28a14 14 0 1 0 0-28z'),@('p','M31 31l11 11'),@('a','M21 17a4 4 0 1 0 0 8a4 4 0 1 0 0-8z'))),
 @('delete',          @(),                  'Toolbar', @(@('p','M9 29L27 11a3 3 0 0 1 4 0l8 8a3 3 0 0 1 0 4L22 40H13z'),@('p','M22 40h20'),@('a','M18 20l12 12'))),
 @('resize',          @(),                  'Toolbar', @(@('p','M30 8h10v10M40 8L27 21'),@('a','M18 40H8V30M8 40l13-13'))),
 @('notes',           @(),                  'Toolbar', @(@('p','M10 6h28a2 2 0 0 1 2 2v32a2 2 0 0 1-2 2H10a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z'),@('a','M15 16h18M15 24h18M15 32h10'))),
 @('line',            @(),                  'Toolbar', @(@('p','M11 37L37 11'),@('a','M11 33a4 4 0 1 0 0 8a4 4 0 1 0 0-8z'),@('a','M37 7a4 4 0 1 0 0 8a4 4 0 1 0 0-8z'))),
 @('rectangle',       @(),                  'Toolbar', @(@('p','M8 12a2 2 0 0 1 2-2h28a2 2 0 0 1 2 2v24a2 2 0 0 1-2 2H10a2 2 0 0 1-2-2z'))),
 @('ellipse',         @(),                  'Toolbar', @(@('p','M24 10c-9.9 0-18 6-18 14s8.1 14 18 14s18-6 18-14S33.9 10 24 10z'))),
 @('polygon',         @(),                  'Toolbar', @(@('p','M8 34L14 12l16-4 10 14-8 16z'),@('a','M14 12v0.5M30 8v0.5M40 22v0.5M32 38v0.5M8 34v0.5'))),
 @('add-simple-pdu',  @(),                  'Toolbar', @(@('p','M7 12h34a2 2 0 0 1 2 2v20a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V14a2 2 0 0 1 2-2z'),@('a','M5 15l19 14 19-14'))),
 @('add-complex-pdu', @(),                  'Toolbar', @(@('p','M5 21l19-13 19 13v15a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2z'),@('a','M5 21l19 13 19-13'))),
 @('drawing-palette', @('iTBPalette'),      'Toolbar', @(@('p','M24 6C14 6 6 13 6 22c0 8 7 10 11 10 3 0 3 3 2 5-1 2 1 5 5 5 11 0 18-8 18-18C42 13 34 6 24 6z'),@('a','M16 20v0.5M24 14v0.5M32 20v0.5'))),
 @('help',            @('iTBHelp'),         'Toolbar', @(@('p','M24 6a18 18 0 1 0 0 36a18 18 0 1 0 0-36z'),@('a','M18 19a6 6 0 1 1 9 5c-2 1-3 2-3 4'),@('a','M24 35v0.5'))),
 @('home',            @(),                  'Toolbar', @(@('p','M7 24L24 8l17 16M12 20v20h24V20'),@('a','M20 40V29h8v11'))),
 @('back',            @(),                  'Toolbar', @(@('p','M30 10L16 24l14 14'))),
 @('4-way-nav',       @(),                  'Toolbar', @(@('p','M24 8v32M8 24h32'),@('a','M18 14l6-6 6 6M18 34l6 6 6-6M14 18l-6 6 6 6M34 18l6 6-6 6'))),
 @('document',        @(),                  'Toolbar', @(@('p','M12 5h17l9 9v27a2 2 0 0 1-2 2H12a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2z'),@('a','M29 5v9h9'),@('a','M16 24h16M16 31h16M16 38h9'))),
 @('report',          @(),                  'Toolbar', @(@('p','M10 6h28a2 2 0 0 1 2 2v32a2 2 0 0 1-2 2H10a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z'),@('a','M15 33v-6M22 33V19M29 33v-9'))),
 @('workspace-list',  @(),                  'Toolbar', @(@('p','M16 12h26M16 24h26M16 36h26'),@('a','M7 12v0.5M7 24v0.5M7 36v0.5'))),
 @('cloud',           @('iTBThing'),        'Toolbar', @(@('p','M14 36a9 9 0 0 1-1-17.9A12 12 0 0 1 36 17a9.5 9.5 0 0 1 1 19z'))),
 @('grid-view',       @(),                  'Toolbar', @(@('p','M8 8h14v14H8zM26 8h14v14H26z'),@('a','M8 26h14v14H8zM26 26h14v14H26z'))),
 @('image',           @(),                  'Toolbar', @(@('p','M8 9h32a2 2 0 0 1 2 2v26a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V11a2 2 0 0 1 2-2z'),@('a','M6 34l11-11 9 9 6-6 10 10'),@('a','M31 18v0.5'))),
 @('activity-wizard', @('iTBActivityWizard'),'Toolbar',@(@('p','M8 40L30 18'),@('a','M30 18l6-6M34 6v6M40 12h-6M38 22v4M40 24h-4'))),
 @('custom-device-dialog', @('iTBCustomDevice'),'Toolbar',@(@('p','M8 14a2 2 0 0 1 2-2h28a2 2 0 0 1 2 2v20a2 2 0 0 1-2 2H10a2 2 0 0 1-2-2z'),@('a','M24 18v12M18 24h12'))),
 @('play',            @(),                  'Simulation',@(@('f','M16 10l22 14-22 14z'))),
 @('pause',           @(),                  'Simulation',@(@('p','M17 10v28M31 10v28'))),
 @('step-backward',   @(),                  'Simulation',@(@('p','M34 10L16 24l18 14'),@('a','M11 10v28'))),
 @('ffw',             @(),                  'Simulation',@(@('f','M7 12l16 12L7 36zM25 12l16 12-16 12z'))),
 @('reset',           @(),                  'Simulation',@(@('p','M38 24a14 14 0 1 1-4.1-9.9'),@('a','M38 8v8h-8'))),
 @('event-list',      @(),                  'Simulation',@(@('p','M16 12h26M16 24h26M16 36h26'),@('a','M7 12v0.5M7 24v0.5M7 36v0.5')))
)

function Brush($hex){ $b = New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($hex)); $b.Freeze(); $b }
function Render-Png($items, $path, $colP, $colA) {
  $dv = New-Object Windows.Media.DrawingVisual
  $dc = $dv.RenderOpen()
  $dc.PushTransform((New-Object Windows.Media.ScaleTransform (64/48.0), (64/48.0)))
  foreach ($it in $items) {
    $col = if ($it[0] -eq 'a') { $colA } else { $colP }
    $pen = New-Object Windows.Media.Pen (Brush $col), 3.2
    $pen.StartLineCap = 'Round'; $pen.EndLineCap = 'Round'; $pen.LineJoin = 'Round'
    $geo = [Windows.Media.Geometry]::Parse($it[1])
    $fill = if ($it[0] -eq 'f') { Brush $col } else { $null }
    $dc.DrawGeometry($fill, $pen, $geo)
  }
  $dc.Pop(); $dc.Close()
  $rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap 64, 64, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
  $rtb.Render($dv)
  $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
  $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
  $fs = [IO.File]::Create($path); $enc.Save($fs); $fs.Close()
}
# PT recolorea los SVG con un único relleno (ignora trazos y colores), igual que los originales, que son formas rellenas.
# Por eso el SVG se emite como UN contorno relleno: los trazos se convierten a geometría con WPF y se unen.
function Svg-Text($items, $colP, $colA) {
  $inv = [Globalization.CultureInfo]::InvariantCulture
  $pen = New-Object Windows.Media.Pen (Brush '#000000'), 3.2
  $pen.StartLineCap = 'Round'; $pen.EndLineCap = 'Round'; $pen.LineJoin = 'Round'
  $acc = $null
  foreach ($it in $items) {
    $g = [Windows.Media.Geometry]::Parse($it[1])
    if ($it[0] -ne 'f') { $g = $g.GetWidenedPathGeometry($pen) }
    elseif ($g -is [Windows.Media.PathGeometry]) { }
    if ($it[0] -eq 'f') {                      # rellenos: se engrosan un poco para igualar el trazo redondeado
      $w = ([Windows.Media.Geometry]::Parse($it[1])).GetWidenedPathGeometry($pen)
      $g = [Windows.Media.Geometry]::Combine($g, $w, 'Union', $null)
    }
    $acc = if ($acc) { [Windows.Media.Geometry]::Combine($acc, $g, 'Union', $null) } else { [Windows.Media.PathGeometry]::CreateFromGeometry($g) }
  }
  $d = $acc.ToString($inv) -replace '^F[01]\s*', ''
  $rule = if ($acc.FillRule -eq 'EvenOdd') { 'evenodd' } else { 'nonzero' }
  "<?xml version=`"1.0`" encoding=`"utf-8`"?>`n<svg xmlns=`"http://www.w3.org/2000/svg`" width=`"48px`" height=`"48px`" viewBox=`"0 0 48 48`">`n<path fill=`"$colP`" fill-rule=`"$rule`" d=`"$d`"/>`n</svg>`n"
}

$count = 0
foreach ($ic in $icons) {
  $svgName, $pngNames, $folder, $items = $ic[0], $ic[1], $ic[2], $ic[3]
  if ($items[0] -is [string]) { $items = ,$items }      # PowerShell aplana un arreglo de un solo elemento
  $dir = Join-Path $out $folder; New-Item -ItemType Directory -Force $dir | Out-Null
  [IO.File]::WriteAllText((Join-Path $dir "$svgName.svg"), (Svg-Text $items $P $A), (New-Object Text.UTF8Encoding $false))
  foreach ($pn in $pngNames) {
    Render-Png $items (Join-Path $dir "$pn.png") $P $A
    $count++
    # solo se genera la variante desactivada si el original la tiene
    if (Test-Path "C:\Program Files\Cisco Packet Tracer 9.0.1\art\$folder\${pn}_disabled.png") {
      Render-Png $items (Join-Path $dir "${pn}_disabled.png") $Dp $Da
      $count++
    }
  }
  $count++
}
"Generados $count archivos en $out"
