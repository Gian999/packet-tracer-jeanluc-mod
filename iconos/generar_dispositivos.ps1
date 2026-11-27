<#
  generar_dispositivos.ps1 - redibuja los iconos de dispositivos de Packet Tracer (topología lógica y paleta inferior)
  con un estilo plano moderno. Mantiene EXACTAMENTE nombre y tamaño de cada archivo original.
  Salida: PT_Mejoras\iconos\nuevo\Workspace\Logical\*.png  y  nuevo\ComponentBox\*.png
  Ejecutar con: powershell -STA -ExecutionPolicy Bypass -File generar_dispositivos.ps1
#>
Add-Type -AssemblyName PresentationCore, WindowsBase, System.Xaml
$out = Join-Path $PSScriptRoot 'nuevo'
$art = 'C:\Program Files\Cisco Packet Tracer 9.0.1\art'

function Col($h){ [Windows.Media.ColorConverter]::ConvertFromString($h) }
function Brush($h){ $b = New-Object Windows.Media.SolidColorBrush (Col $h); $b.Freeze(); $b }
function GradV($top,$bot){ $g = New-Object Windows.Media.LinearGradientBrush; $g.StartPoint = '0,0'; $g.EndPoint = '0,1'
  $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $top), 0.0)); $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $bot), 1.0)); $g.Freeze(); $g }
function Geo($d){ [Windows.Media.Geometry]::Parse($d) }

# paleta
$TOP1 = '#8BE0F3'; $TOP2 = '#3DB2D2'; $SID1 = '#1E92B3'; $SID2 = '#0D6C8C'; $DARK = '#0B4F68'; $WHITE = '#FFFFFF'
$INK = '#1B3A57'

# ---------- glifos sobre una cuadrícula de 100x100 (con volumen: degradados, brillos, sombras, puertos y LEDs) ----------
function GradH3($c1,$c2,$c3){ $g = New-Object Windows.Media.LinearGradientBrush; $g.StartPoint='0,0'; $g.EndPoint='1,0'
  $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $c1),0.0)); $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $c2),0.45)); $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $c3),1.0)); $g.Freeze(); $g }
function Radial($c1,$c2){ $g = New-Object Windows.Media.RadialGradientBrush; $g.GradientOrigin='0.4,0.3'; $g.Center='0.5,0.5'; $g.RadiusX=0.7; $g.RadiusY=0.7
  $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $c1),0.0)); $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $c2),1.0)); $g.Freeze(); $g }
function Pen($hex,$w){ $p = New-Object Windows.Media.Pen (Brush $hex),$w; $p.StartLineCap='Round'; $p.EndLineCap='Round'; $p.LineJoin='Round'; $p }
function Shadow($dc,$cx,$cy,$rx,$ry){ $g = New-Object Windows.Media.RadialGradientBrush; $g.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.Color]::FromArgb(70,11,31,48)),0.0)); $g.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.Color]::FromArgb(0,11,31,48)),1.0)); $g.Freeze()
  $dc.DrawEllipse($g,$null,(New-Object Windows.Point $cx,$cy),$rx,$ry) }
$GLOSS = [Windows.Media.Color]::FromArgb(110,255,255,255)

function Glyph-Router($dc){
  Shadow $dc 50 84 46 9
  $dc.DrawGeometry((GradH3 '#127594' '#35B0D2' '#0B5A75'), $null, (Geo 'M8 38 L8 62 C8 74 28 80 50 80 C72 80 92 74 92 62 L92 38 Z'))
  $dc.DrawGeometry((Radial '#C4F2FC' '#3FB4D5'), $null, (Geo 'M50 14 C73 14 92 25 92 38 C92 51 73 62 50 62 C27 62 8 51 8 38 C8 25 27 14 50 14 Z'))
  $dc.DrawGeometry($null,(Pen '#E9FAFF' 1.6),(Geo 'M13 36 C16 26 32 18 50 17.5 C68 18 84 26 87 36'))
  $dc.DrawGeometry($null,(Pen '#0B5A75' 1.2),(Geo 'M8 38 C8 51 27 62 50 62 C73 62 92 51 92 38'))
  $ar = Geo 'M25 38H75 M67 31L76 38L67 45 M33 31L24 38L33 45 M50 24V52 M43 31L50 24L57 31 M43 45L50 52L57 45'
  $dc.DrawGeometry($null,(Pen $DARK 8),$ar); $dc.DrawGeometry($null,(Pen $WHITE 4.4),$ar)
}
function Glyph-Switch($dc){
  Shadow $dc 50 82 48 8
  $dc.DrawGeometry((GradH3 '#127594' '#2AA3C4' '#0D6C8C'), $null, (Geo 'M4 54 L76 54 L76 72 C76 76 73 78 69 78 L10 78 C6 78 4 76 4 72 Z'))
  $dc.DrawGeometry((GradV '#1B8DB0' '#093F54'), $null, (Geo 'M76 54 L96 32 L96 50 C96 54 94 56 91 58 L76 72 Z'))
  $dc.DrawGeometry((Radial '#C4F2FC' '#3FB4D5'), $null, (Geo 'M4 54 L24 30 L96 30 L76 54 Z'))
  $dc.DrawGeometry($null,(Pen '#E9FAFF' 1.5),(Geo 'M7 52 L25 32 L93 32'))
  $dc.DrawGeometry((Brush '#08394D'), $null, (Geo 'M10 60 H18 V68 H10 Z M21 60 H29 V68 H21 Z M32 60 H40 V68 H32 Z M43 60 H51 V68 H43 Z M54 60 H62 V68 H54 Z M65 60 H71 V68 H65 Z'))
  $dc.DrawGeometry((Brush '#7DF0A8'), $null, (Geo 'M11 71 H15 V73 H11 Z M22 71 H26 V73 H22 Z'))
  $ar = Geo 'M32 38H78 M72 33L79 38L72 43 M28 47H70 M34 42L27 47L34 52'
  $dc.DrawGeometry($null,(Pen $DARK 7.5),$ar); $dc.DrawGeometry($null,(Pen $WHITE 4),$ar)
}
function Glyph-Cloud($dc){
  Shadow $dc 50 84 40 6
  $dc.DrawGeometry((GradV '#9BE6F6' '#0F7390'), $null, (Geo 'M28 76 C10 76 6 56 24 50 C24 30 52 20 66 36 C84 30 98 54 82 66 C86 76 76 76 70 76 Z'))
  $dc.DrawGeometry($null,(Pen '#E9FAFF' 2),(Geo 'M20 54 C24 44 34 38 44 36'))
  $dc.DrawGeometry($null,(Pen '#0B5A75' 1.2),(Geo 'M28 76 H70'))
}
function Glyph-PC($dc){
  Shadow $dc 52 90 44 6
  $dc.DrawGeometry((GradV '#10657F' '#0B3F52'), $null, (Geo 'M14 10 H66 Q70 10 70 14 V58 Q70 62 66 62 H14 Q10 62 10 58 V14 Q10 10 14 10 Z'))
  $dc.DrawGeometry((GradV '#CFF4FC' '#4FB9D6'), $null, (Geo 'M16 16 H64 V56 H16 Z'))
  $dc.DrawGeometry((New-Object Windows.Media.SolidColorBrush $GLOSS), $null, (Geo 'M16 16 H48 L16 44 Z'))
  $dc.DrawGeometry((Brush $SID2), $null, (Geo 'M32 62 H48 L52 74 H28 Z'))
  $dc.DrawGeometry((GradV '#35B0D2' '#0D6C8C'), $null, (Geo 'M20 76 H60 Q64 76 63 80 L61 86 H19 L17 80 Q16 76 20 76 Z'))
  $dc.DrawGeometry((Brush '#08394D'), $null, (Geo 'M23 79 H29 V81 H23 Z M32 79 H38 V81 H32 Z M41 79 H47 V81 H41 Z M50 79 H56 V81 H50 Z'))
  $dc.DrawGeometry((GradH3 '#35B0D2' '#1E92B3' '#0D6C8C'), $null, (Geo 'M74 12 H92 Q95 12 95 15 V84 Q95 87 92 87 H74 Q71 87 71 84 V15 Q71 12 74 12 Z'))
  $dc.DrawGeometry((Brush '#08394D'), $null, (Geo 'M76 20 H90 V25 H76 Z M76 29 H90 V34 H76 Z'))
  $dc.DrawGeometry((Brush '#7DF0A8'), $null, (Geo 'M83 76 a3 3 0 1 0 0.01 0 Z'))
}
function Glyph-Laptop($dc){
  Shadow $dc 50 88 46 6
  $dc.DrawGeometry((GradV '#10657F' '#0B3F52'), $null, (Geo 'M24 12 H76 Q80 12 80 16 V58 H20 V16 Q20 12 24 12 Z'))
  $dc.DrawGeometry((GradV '#CFF4FC' '#4FB9D6'), $null, (Geo 'M26 18 H74 V52 H26 Z'))
  $dc.DrawGeometry((New-Object Windows.Media.SolidColorBrush $GLOSS), $null, (Geo 'M26 18 H52 L26 44 Z'))
  $dc.DrawGeometry((GradV '#35B0D2' '#0D6C8C'), $null, (Geo 'M10 62 H90 L96 78 Q97 84 90 84 H10 Q3 84 4 78 Z'))
  $dc.DrawGeometry((Brush '#08394D'), $null, (Geo 'M14 67 H86 V70 H14 Z'))
  $dc.DrawGeometry((Brush '#08394D'), $null, (Geo 'M40 74 H60 V78 H40 Z'))
}
function Glyph-Server($dc){
  Shadow $dc 50 94 30 5
  $dc.DrawGeometry((GradH3 '#127594' '#2AA3C4' '#0B5A75'), $null, (Geo 'M26 8 H74 Q80 8 80 14 V86 Q80 92 74 92 H26 Q20 92 20 86 V14 Q20 8 26 8 Z'))
  foreach($y in 18,40,62){
    $dc.DrawGeometry((GradV '#E9FAFF' '#9CD9EA'), $null, (Geo "M28 $y H72 V$($y+16) H28 Z"))
    $dc.DrawGeometry((Brush '#08394D'), $null, (Geo "M32 $($y+6) H52 V$($y+10) H32 Z"))
    $dc.DrawGeometry((Brush '#7DF0A8'), $null, (Geo "M62 $($y+8) a2.6 2.6 0 1 0 0.01 0 Z"))
    $dc.DrawGeometry((Brush '#FFC857'), $null, (Geo "M68 $($y+8) a2.6 2.6 0 1 0 0.01 0 Z"))
  }
  $dc.DrawGeometry($null,(Pen '#E9FAFF' 1.4),(Geo 'M24 14 Q24 10 28 10 H72'))
}
function Glyph-Hub($dc){
  Shadow $dc 50 76 46 6
  $dc.DrawGeometry((GradV '#35B0D2' '#0D6C8C'), $null, (Geo 'M6 36 H94 Q98 36 98 40 V68 Q98 72 94 72 H6 Q2 72 2 68 V40 Q2 36 6 36 Z'))
  $dc.DrawGeometry($null,(Pen '#E9FAFF' 1.4),(Geo 'M6 38 H94'))
  $dc.DrawGeometry((Brush '#08394D'), $null, (Geo 'M16 46 H30 V60 H16 Z M36 46 H50 V60 H36 Z M56 46 H70 V60 H56 Z M76 46 H90 V60 H76 Z'))
  $dc.DrawGeometry((Brush '#7DF0A8'), $null, (Geo 'M21 63 H25 V65 H21 Z M41 63 H45 V65 H41 Z'))
}
function Glyph-AP($dc){
  Shadow $dc 50 80 46 5
  $dc.DrawGeometry((GradV '#35B0D2' '#0D6C8C'), $null, (Geo 'M8 56 H92 Q98 56 98 62 V72 Q98 78 92 78 H8 Q2 78 2 72 V62 Q2 56 8 56 Z'))
  $dc.DrawGeometry($null,(Pen '#E9FAFF' 1.4),(Geo 'M8 58 H92'))
  $dc.DrawGeometry($null,(Pen $SID1 5),(Geo 'M32 40 Q50 22 68 40 M40 48 Q50 38 60 48'))
  $dc.DrawGeometry((Brush $SID1),$null,(Geo 'M50 52 a3 3 0 1 0 0.01 0 Z'))
  $dc.DrawGeometry((Brush '#7DF0A8'), $null, (Geo 'M84 67 a2.5 2.5 0 1 0 0.01 0 Z'))
}
function Glyph-Folder($dc){
  Shadow $dc 50 88 42 5
  $dc.DrawGeometry((GradV $TOP2 $SID2), $null, (Geo 'M8 24 Q8 18 14 18 H38 L46 28 H86 Q92 28 92 34 V78 Q92 84 86 84 H14 Q8 84 8 78 Z'))
  $dc.DrawGeometry((GradV '#BFF0FA' $TOP2), $null, (Geo 'M8 40 Q8 36 13 36 H90 Q95 36 94 41 L88 80 Q87 84 82 84 H14 Q8 84 8 78 Z'))
  $dc.DrawGeometry($null,(Pen '#FFFFFF' 1.4),(Geo 'M12 38 H88'))
}
function Glyph-Cat0($dc){
  $dc.PushTransform((New-Object Windows.Media.TranslateTransform -5,-6)); $dc.PushTransform((New-Object Windows.Media.ScaleTransform 0.62,0.62)); Glyph-Router $dc; $dc.Pop(); $dc.Pop()
  $dc.PushTransform((New-Object Windows.Media.TranslateTransform 22,36)); $dc.PushTransform((New-Object Windows.Media.ScaleTransform 0.78,0.78)); Glyph-Switch $dc; $dc.Pop(); $dc.Pop()
}
function Glyph-Cat1($dc){
  $dc.PushTransform((New-Object Windows.Media.TranslateTransform 2,4)); $dc.PushTransform((New-Object Windows.Media.ScaleTransform 0.95,0.95)); Glyph-PC $dc; $dc.Pop(); $dc.Pop()
}
# ---------- render ----------
function Render($w,$h,$path,[scriptblock]$draw){
  $dv = New-Object Windows.Media.DrawingVisual
  $dc = $dv.RenderOpen()
  & $draw $dc
  $dc.Close()
  $rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap $w,$h,96,96,([Windows.Media.PixelFormats]::Pbgra32)
  $rtb.Render($dv)
  $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
  $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
  New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
  $fs = [IO.File]::Create($path); $enc.Save($fs); $fs.Close()
}
# dibuja un glifo (cuadrícula 100x100) centrado en un rectángulo, conservando proporción
$BB = @{ 'Glyph-Router'=@(8,14,84,68); 'Glyph-Switch'=@(4,30,92,48); 'Glyph-Cloud'=@(6,24,92,52); 'Glyph-PC'=@(10,8,86,80);
         'Glyph-Laptop'=@(4,12,92,72); 'Glyph-Server'=@(20,8,60,84); 'Glyph-Hub'=@(2,36,96,36); 'Glyph-AP'=@(2,28,96,50);
         'Glyph-Folder'=@(8,18,86,66); 'Glyph-Cat0'=@(0,0,100,100); 'Glyph-Cat1'=@(0,0,100,100) }
function Fit($dc,$glyph,$x,$y,$w,$h){
  $b = $BB[$glyph]; if(-not $b){ $b = @(0,0,100,100) }
  $s = [Math]::Min($w/[double]$b[2],$h/[double]$b[3])
  $tx = $x + ($w - $b[2]*$s)/2 - $b[0]*$s; $ty = $y + ($h - $b[3]*$s)/2 - $b[1]*$s
  $dc.PushTransform((New-Object Windows.Media.TranslateTransform $tx,$ty))
  $dc.PushTransform((New-Object Windows.Media.ScaleTransform $s,$s))
  & $glyph $dc
  $dc.Pop(); $dc.Pop()
}
function Text($dc,$txt,$cx,$y,$size,$col){
  $tf = New-Object Windows.Media.Typeface 'Segoe UI Semibold'
  $ft = New-Object Windows.Media.FormattedText $txt,([Globalization.CultureInfo]::InvariantCulture),([Windows.FlowDirection]::LeftToRight),$tf,$size,(Brush $col),1.25
  $ft.TextAlignment = 'Center'
  $dc.DrawText($ft, (New-Object Windows.Point $cx,$y))
}

$n = 0
# ===== 1) topología lógica: mismo nombre y tamaño que los @2x originales =====
$logical = @(
  @('iRouter@2x',90,62,'Glyph-Router'), @('iSwitch@2x',100,49,'Glyph-Switch'), @('iSwitch3560@2x',74,74,'Glyph-Switch'),
  @('iWorkstation@2x',90,75,'Glyph-PC'), @('iLaptop@2x',110,76,'Glyph-Laptop'), @('iServer@2x',64,105,'Glyph-Server'),
  @('iCloud@2x',100,56,'Glyph-Cloud'), @('iHub@2x',68,62,'Glyph-Hub'), @('iAccessPoint@2x',100,44,'Glyph-AP'),
  @('iLightWeightAccessPoint@2x',100,44,'Glyph-AP'), @('iBridge@2x',68,57,'Glyph-Hub'), @('iRepeater@2x',75,51,'Glyph-Hub'),
  @('iHomeRouter@2x',100,89,'Glyph-Router'), @('iLinksys@2x',100,89,'Glyph-Router'), @('iMultiuserCloud@2x',144,95,'Glyph-Cloud')
)
foreach($l in $logical){
  $f = Join-Path $art "Workspace\Logical\$($l[0]).png"; if(-not (Test-Path $f)){ continue }
  $g = $l[3]; $w=$l[1]; $h=$l[2]
  $draw = { param($dc) Fit $dc $g 1 1 ($w-2) ($h-2) }.GetNewClosure()
  Render $w $h (Join-Path $out "Workspace\Logical\$($l[0]).png") $draw
  $n++
}

# ===== 2) paleta inferior: tarjetas de modelo 128x128 =====
$cardTop = '#F6F9FC'; $cardBot = '#DCE5EE'; $cardLine = '#B7C6D5'
function Card-Model($file,$label,$glyph){
  $path = Join-Path $out "ComponentBox\$file.png"
  if(-not (Test-Path (Join-Path $art "ComponentBox\$file.png"))){ return }
  $lines = $label -split '/'
  $draw = {
    param($dc)
    $card = Geo 'M14 4 H114 Q124 4 124 14 V114 Q124 124 114 124 H14 Q4 124 4 114 V14 Q4 4 14 4 Z'
    $dc.DrawGeometry((New-Object Windows.Media.SolidColorBrush ([Windows.Media.Color]::FromArgb(40,11,31,48))),$null,(Geo 'M14 8 H114 Q124 8 124 18 V118 Q124 128 114 128 H14 Q4 128 4 118 V18 Q4 8 14 8 Z'))
    $dc.DrawGeometry((GradV $cardTop $cardBot),(New-Object Windows.Media.Pen (Brush $cardLine),2.5),$card)
    $dc.DrawGeometry($null,(New-Object Windows.Media.Pen (Brush '#FFFFFF'),1.6),(Geo 'M10 16 Q10 8 18 8 H110 Q118 8 118 16'))
    $gh = if($lines.Count -gt 1){ 62 } else { 74 }
    Fit $dc $glyph 14 10 100 $gh
    if($lines.Count -gt 1){ Text $dc $lines[0] 64 76 22 $INK; Text $dc $lines[1] 64 98 19 $INK } else { Text $dc $lines[0] 64 88 26 $INK }
  }.GetNewClosure()
  Render 128 128 $path $draw
  $script:n++
}
$R = 'Glyph-Router'; $S = 'Glyph-Switch'
$models = @(
  @('Specific1702_40x40','1702',$R), @('Specific1841_40x40','1841',$R), @('Specific1941_40x40','1941',$R), @('Specific2620XM_40x40','2620XM',$R), @('Specific2621XM_40x40','2621XM',$R),
  @('Specific2811_40x40','2811',$R), @('Specific2901_40x40','2901',$R), @('Specific2911_40x40','2911',$R), @('Specific4321_40x40','4321',$R), @('Specific4331_40x40','4331',$R),
  @('Specific819HGW_40x40','819HGW',$R), @('Specific819IOX_40x40','819IOX',$R), @('Specific829_40x40','829',$R), @('Specific8200_40x40','PT8200',$R),
  @('SpecificComponentBoxIR8340','IR8340',$R), @('Specific_IR1101','IR1101',$R), @('SpecificArtificialRouter_40x40','PT-Router',$R), @('SpecificArtificialRouterEmpty_40x40','PT-Router',$R),
  @('Specific2950-24_40x40','2950/24',$S), @('Specific2950T_40x40','2950T',$S), @('Specific2960_40x40','2960',$S), @('Specific3560_24PS_40x40','3560/24PS',$S), @('Specific3650','3650/24PS',$S),
  @('SpecificIE3400','IE3400',$S), @('SpecificArtificialSwitch_40x40','PT-Switch',$S), @('SpecificArtificialSwitchEmpty_40x40','PT-Switch',$S),
  @('SpecificArtificialCloud_40x40','PT-Cloud','Glyph-Cloud'), @('SpecificArtificialCloudEmpty_40x40','PT-Cloud','Glyph-Cloud'),
  @('SpecificArtificialLaptop_40x40','Laptop','Glyph-Laptop'), @('SpecificArtificialServer_40x40','Server','Glyph-Server'),
  @('SpecificArtificialWorkstation_40x40','PC','Glyph-PC'), @('SpecificArtificialHub_40x40','Hub','Glyph-Hub'),
  @('SpecificArtificialAccessPoint_40x40','AccessPoint','Glyph-AP'), @('SpecificArtificialBridge_40x40','Bridge','Glyph-Hub'),
  @('SpecificArtificialRepeater_40x40','Repeater','Glyph-Hub')
)
foreach($m in $models){ Card-Model $m[0] $m[1] $m[2] }

# ===== 3) categorías (group0..5 y _on) =====
$cats = @{ 'group0'='Glyph-Cat0'; 'group1'='Glyph-Cat1'; 'group4'='Glyph-Folder'; 'group5'='Glyph-Cloud' }
foreach($k in $cats.Keys){
  foreach($on in @($false,$true)){
    $name = if($on){ "${k}_on" } else { $k }
    if(-not (Test-Path (Join-Path $art "ComponentBox\$name.png"))){ continue }
    $gl = $cats[$k]
    $draw = {
      param($dc)
      if($on){ $dc.DrawGeometry((Brush '#BDEFFF'),(New-Object Windows.Media.Pen (Brush '#0B1620'),4),(Geo 'M12 2 H116 Q126 2 126 12 V116 Q126 126 116 126 H12 Q2 126 2 116 V12 Q2 2 12 2 Z')) }
      Fit $dc $gl 8 8 112 112
    }.GetNewClosure()
    Render 128 128 (Join-Path $out "ComponentBox\$name.png") $draw
    $n++
  }
}
# ===== 4) subcategorías de 25x25 =====
foreach($p in @(@('Router25x25','Glyph-Router'), @('Hub25x25','Glyph-Hub'))){
  if(-not (Test-Path (Join-Path $art "ComponentBox\$($p[0]).png"))){ continue }
  $gl=$p[1]; $draw = { param($dc) Fit $dc $gl 0 0 25 25 }.GetNewClosure(); Render 25 25 (Join-Path $out "ComponentBox\$($p[0]).png") $draw; $n++
}
"Generados $n iconos de dispositivos en $out"
