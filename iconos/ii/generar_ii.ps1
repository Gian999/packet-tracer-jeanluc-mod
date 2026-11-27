<#
  generar_ii.ps1 - iconos de dispositivos de Packet Tracer con glifos de Tabler Icons (MIT, https://tabler.io/icons)
  Descarga (curl) los SVG a ii\fuentes\ si faltan, lee SOLO los atributos de forma (d, cx, cy, r, ...) y los dibuja con WPF
  en 2 tonos. Salida: ..\nuevo\ComponentBox\*.png  y  ..\nuevo\Workspace\Logical\*.png  (mismo nombre y tamaño que el original).
  No toca los archivos generados por generar_dispositivos.ps1 / generar_iconos.ps1.
  Ejecutar: powershell -STA -ExecutionPolicy Bypass -File generar_ii.ps1
#>
Add-Type -AssemblyName PresentationCore, WindowsBase, System.Xaml, System.Drawing
$here = $PSScriptRoot
$out  = Join-Path (Split-Path $here) 'nuevo'
$art  = 'C:\Program Files\Cisco Packet Tracer 9.0.1\art'
$src  = Join-Path $here 'fuentes'
New-Item -ItemType Directory -Force $src | Out-Null
$INV = [Globalization.CultureInfo]::InvariantCulture

# ---------------- utilidades WPF ----------------
function Col($h){ [Windows.Media.ColorConverter]::ConvertFromString($h) }
function Brush($h){ $b = New-Object Windows.Media.SolidColorBrush (Col $h); $b.Freeze(); $b }
function BrushA($h,$a){ $c = Col $h; $c.A = $a; $b = New-Object Windows.Media.SolidColorBrush $c; $b.Freeze(); $b }
function GradV($top,$bot){ $g = New-Object Windows.Media.LinearGradientBrush; $g.StartPoint = '0,0'; $g.EndPoint = '0,1'
  $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $top), 0.0)); $g.GradientStops.Add((New-Object Windows.Media.GradientStop (Col $bot), 1.0)); $g.Freeze(); $g }
function Geo($d){ [Windows.Media.Geometry]::Parse($d) }
function Pen($hex,$w){ $p = New-Object Windows.Media.Pen (Brush $hex),$w; $p.StartLineCap='Round'; $p.EndLineCap='Round'; $p.LineJoin='Round'; $p }
function PenA($hex,$a,$w){ $p = New-Object Windows.Media.Pen (BrushA $hex $a),$w; $p.StartLineCap='Round'; $p.EndLineCap='Round'; $p.LineJoin='Round'; $p }

$MAIN = '#1B3A57'; $ACC = '#0A7B9B'; $FILLC = '#D4EEF7'; $FILLL = '#BFF0FA'

# ---------------- descarga y lectura de iconos Tabler ----------------
function Get-TablerSvg($name){
  $f = Join-Path $src "$name.svg"
  if(-not (Test-Path $f)){
    & curl.exe -sL -f -o $f "https://raw.githubusercontent.com/tabler/tabler-icons/main/icons/outline/$name.svg" 2>$null
    if($LASTEXITCODE -ne 0){ Remove-Item $f -ErrorAction SilentlyContinue; throw "No se pudo descargar el icono Tabler '$name' (404?)" }
  }
  $f
}
function Attr($s,$n){ $m=[regex]::Match($s,'(?<![\w-])'+$n+'\s*=\s*"([^"]*)"'); if($m.Success){ $m.Groups[1].Value } else { $null } }
function Num($v,$def=0){ if($v -eq $null -or $v -eq ''){ return [double]$def }; [double]::Parse(($v -replace '[^0-9eE\.\-\+]',''),$INV) }
$DOK = '^[MmLlHhVvCcSsQqTtAaZz0-9eE\.,\s\+\-]+$'
function Parse-Transform($t){
  $g = New-Object Windows.Media.TransformGroup
  foreach($m in [regex]::Matches($t,'(\w+)\(([^)]*)\)')){
    $a = @($m.Groups[2].Value -split '[\s,]+' | ?{ $_ -ne '' } | %{ [double]::Parse($_,$INV) })
    switch($m.Groups[1].Value){
      'translate' { $g.Children.Add((New-Object Windows.Media.TranslateTransform $a[0],$(if($a.Count -gt 1){$a[1]}else{0}))) }
      'scale'     { $g.Children.Add((New-Object Windows.Media.ScaleTransform $a[0],$(if($a.Count -gt 1){$a[1]}else{$a[0]}))) }
      'rotate'    { if($a.Count -ge 3){ $g.Children.Add((New-Object Windows.Media.RotateTransform $a[0],$a[1],$a[2])) } else { $g.Children.Add((New-Object Windows.Media.RotateTransform $a[0])) } }
    }
  }
  $g
}
$SYN = @{}   # iconos sintéticos (paneles de parcheo) en cuadrícula propia
function Make-Panel($rows){
  $l = New-Object Collections.ArrayList
  for($r=0;$r -lt $rows;$r++){
    $y = 2 + 9*$r
    [void]$l.Add("M4 ${y}h40a2 2 0 0 1 2 2v2a2 2 0 0 1 -2 2h-40a2 2 0 0 1 -2 -2v-2a2 2 0 0 1 2 -2")
  }
  for($r=0;$r -lt $rows;$r++){ for($i=0;$i -lt 6;$i++){ [void]$l.Add(("M{0} {1}l0 .01" -f (10+6*$i),(5+9*$r))) } }
  ,@($l)
}
$SYN['panel1'] = Make-Panel 1; $SYN['panel3'] = Make-Panel 3
# torre elÃ©ctrica (no existe en Tabler): mismo trazo redondeado, cuadrÃ­cula 24
$SYN['pylon'] = ,@('M12 2l-5 20 M12 2l5 20 M9.5 22h5','M7 9h10 M8.4 15h7.2 M12 2v4','M9.2 9l5.6 6 M14.8 9l-5.6 6 M5 5.5h14')
$ICONCACHE = @{}
function Load-Icon($name){
  if($ICONCACHE.ContainsKey($name)){ return $ICONCACHE[$name] }
  $list = New-Object Collections.ArrayList
  if($SYN.ContainsKey($name)){
    foreach($d in $SYN[$name]){ $g = Geo $d; $g.Freeze(); [void]$list.Add($g) }
  } else {
    $txt = [IO.File]::ReadAllText((Get-TablerSvg $name))
    $txt = [regex]::Replace($txt,'<!--.*?-->','',[Text.RegularExpressions.RegexOptions]::Singleline)
    foreach($m in [regex]::Matches($txt,'<(path|circle|rect|line|ellipse|polyline|polygon)\b([^>]*)>',[Text.RegularExpressions.RegexOptions]::Singleline)){
      $k = $m.Groups[1].Value; $a = $m.Groups[2].Value; $g = $null
      switch($k){
        'path'    { $d = Attr $a 'd'; if($d -and $d -match $DOK){ $g = Geo $d } }
        'circle'  { $g = New-Object Windows.Media.EllipseGeometry (New-Object Windows.Point (Num (Attr $a 'cx')),(Num (Attr $a 'cy'))),(Num (Attr $a 'r')),(Num (Attr $a 'r')) }
        'ellipse' { $g = New-Object Windows.Media.EllipseGeometry (New-Object Windows.Point (Num (Attr $a 'cx')),(Num (Attr $a 'cy'))),(Num (Attr $a 'rx')),(Num (Attr $a 'ry')) }
        'rect'    { $rx = Num (Attr $a 'rx') (Num (Attr $a 'ry')); $g = New-Object Windows.Media.RectangleGeometry (New-Object Windows.Rect (Num (Attr $a 'x')),(Num (Attr $a 'y')),(Num (Attr $a 'width')),(Num (Attr $a 'height'))),$rx,$rx }
        'line'    { $g = New-Object Windows.Media.LineGeometry (New-Object Windows.Point (Num (Attr $a 'x1')),(Num (Attr $a 'y1'))),(New-Object Windows.Point (Num (Attr $a 'x2')),(Num (Attr $a 'y2'))) }
        { $_ -in 'polyline','polygon' } {
          $pts = @((Attr $a 'points') -split '[\s,]+' | ?{ $_ -ne '' } | %{ [double]::Parse($_,$INV) })
          if($pts.Count -ge 4){ $d = "M$($pts[0]) $($pts[1])"; for($i=2;$i -lt $pts.Count-1;$i+=2){ $d += " L$($pts[$i]) $($pts[$i+1])" }; if($k -eq 'polygon'){ $d += ' Z' }; $g = Geo $d }
        }
      }
      if($g){
        $t = Attr $a 'transform'
        if($t){ $g = $g.Clone(); $g.Transform = Parse-Transform $t }
        if($g.CanFreeze){ $g.Freeze() }
        [void]$list.Add($g)
      }
    }
  }
  $ICONCACHE[$name] = ,@($list)
  $ICONCACHE[$name]
}

# qué trazos son principales (main) y cuáles llevan relleno suave (fill); el resto es acento
$OPT = @{
  'wifi'=@{m=@(2,3);f=@()}; 'access-point'=@{m=@(0,2,4);f=@()}; 'antenna'=@{m=@(2,5);f=@()}; 'arrows-exchange'=@{m=@(0);f=@()}
  'broadcast'=@{m=@(0);f=@()}; 'building-broadcast-tower'=@{m=@(3,4);f=@()}; 'cloud-network'=@{m=@(4);f=@(4)}
  'device-landline-phone'=@{m=@(0,1);f=@(0,1)}; 'headphones'=@{m=@(0,1,2);f=@(0,1)}; 'headset'=@{m=@(0,2,3);f=@()}
  'home'=@{m=@(0,1);f=@(0,1)}; 'layout-grid'=@{m=@(0,1,2,3);f=@(0,1,2,3)}; 'link'=@{m=@(1,2);f=@()}
  'printer'=@{m=@(0,1,2);f=@(0,1,2)}; 'radar'=@{m=@(2);f=@()}; 'server'=@{m=@(0,1);f=@(0,1)}; 'server-2'=@{m=@(0,1);f=@(0,1)}
  'server-bolt'=@{m=@(0,1);f=@(0,1)}; 'server-cog'=@{m=@(0,1);f=@(0,1)}; 'database'=@{m=@(0,1,2);f=@(0,1,2)}
  'sitemap'=@{m=@(0,1,2);f=@(0,1,2)}; 'switch-horizontal'=@{m=@(0,1);f=@()}; 'terminal-2'=@{m=@(2);f=@(2)}
  'topology-bus'=@{m=@(0,1,2);f=@(0,1,2)}; 'topology-full'=@{m=@(0,1,2,3);f=@(0,1,2,3)}; 'topology-ring'=@{m=@(0,1,2,3);f=@(0,1,2,3)}
  'topology-star-3'=@{m=@(0,1,2,3,4,5,6);f=@(0,1,2,3,4,5,6)}; 'usb'=@{m=@(0,1);f=@()}; 'zoom-scan'=@{m=@(2,3,4,5);f=@()}
  'device-computer-camera'=@{m=@(0,2);f=@(0)}; 'eye'=@{m=@(1);f=@(1)}; 'plug-connected'=@{m=@(0,1);f=@(0,1)}
  'stack-2'=@{m=@(0,1,2);f=@(0)}; 'users-group'=@{m=@(0,1,2,3,4,5);f=@(0,2,4)}; 'network'=@{m=@(0,4,5,6,7);f=@(0)}
  'line-dashed'=@{m=@(0,1,2);f=@()}; 'arrows-split-2'=@{m=@(0,1);f=@()}; 'panel1'=@{m=@(0);f=@(0)}; 'pylon'=@{m=@(0);f=@()}; 'building-factory-2'=@{m=@(1,2);f=@(2)}; 'building-community'=@{m=@(0);f=@(0)}; 'container'=@{m=@(5);f=@(5)}; 'dashboard'=@{m=@(2);f=@(2)}; 'bulb'=@{m=@(1);f=@(1)}; 'building-skyscraper'=@{m=@(1,2);f=@(1,2)}; 'panel3'=@{m=@(0,1,2);f=@(0,1,2)}
}
function Get-Opt($name){ if($OPT.ContainsKey($name)){ $OPT[$name] } else { @{m=@(0);f=@(0)} } }

# dibuja un icono Tabler dentro de (x,y,w,h) conservando proporción
function Draw-Glyph($dc,$name,$x,$y,$w,$h,$sw,$main,$acc,$fillHex,$shadow){
  $geos = Load-Icon $name; $o = Get-Opt $name
  $pen = Pen $main $sw
  $r = [Windows.Rect]::Empty
  foreach($g in $geos){ $r = [Windows.Rect]::Union($r,$g.GetRenderBounds($pen)) }
  $s = [Math]::Min($w/$r.Width,$h/$r.Height)
  $tx = $x + ($w - $r.Width*$s)/2 - $r.X*$s; $ty = $y + ($h - $r.Height*$s)/2 - $r.Y*$s
  $dc.PushTransform((New-Object Windows.Media.TranslateTransform $tx,$ty)); $dc.PushTransform((New-Object Windows.Media.ScaleTransform $s,$s))
  if($shadow){
    $dc.PushTransform((New-Object Windows.Media.TranslateTransform 0.5,0.9))
    $sp = PenA '#0B1F30' 55 $sw
    foreach($g in $geos){ $dc.DrawGeometry($null,$sp,$g) }
    $dc.Pop()
  }
  $fb = Brush $fillHex
  foreach($i in $o.f){ if($i -lt $geos.Count){ $dc.DrawGeometry($fb,$null,$geos[$i]) } }
  $ap = Pen $acc $sw
  for($i=0;$i -lt $geos.Count;$i++){ if($o.m -notcontains $i){ $dc.DrawGeometry($null,$ap,$geos[$i]) } }
  foreach($i in $o.m){ if($i -lt $geos.Count){ $dc.DrawGeometry($null,$pen,$geos[$i]) } }
  $dc.Pop(); $dc.Pop()
}

# ---------------- render ----------------
function Save-Visual($dv,$w,$h,$path){
  $rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap $w,$h,96,96,([Windows.Media.PixelFormats]::Pbgra32)
  $rtb.Render($dv)
  $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
  $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($rtb))
  New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
  $fs = [IO.File]::Create($path); $enc.Save($fs); $fs.Close()
}
function Make-Text($txt,$size,$col,$maxW){
  $tf = New-Object Windows.Media.Typeface 'Segoe UI Semibold'
  $ft = New-Object Windows.Media.FormattedText $txt,$INV,([Windows.FlowDirection]::LeftToRight),$tf,$size,(Brush $col),1.0
  if($ft.Width -gt $maxW){ $size = $size*$maxW/$ft.Width; $ft = New-Object Windows.Media.FormattedText $txt,$INV,([Windows.FlowDirection]::LeftToRight),$tf,$size,(Brush $col),1.0 }
  $ft.TextAlignment = 'Center'; $ft
}
function Pad-Name($n){ $n }
# archivos ya generados por generar_dispositivos.ps1 (no se sobrescriben)
$PROT = @{}
foreach($n in 'group0','group0_on','group1','group1_on','group4','group4_on','group5','group5_on','Hub25x25','Router25x25','Specific1702_40x40','Specific1841_40x40','Specific1941_40x40','Specific2620XM_40x40','Specific2621XM_40x40','Specific2811_40x40','Specific2901_40x40','Specific2911_40x40','Specific2950-24_40x40','Specific2950T_40x40','Specific2960_40x40','Specific3560_24PS_40x40','Specific3650','Specific4321_40x40','Specific4331_40x40','Specific819HGW_40x40','Specific819IOX_40x40','Specific8200_40x40','Specific829_40x40','SpecificArtificialAccessPoint_40x40','SpecificArtificialBridge_40x40','SpecificArtificialCloudEmpty_40x40','SpecificArtificialCloud_40x40','SpecificArtificialHub_40x40','SpecificArtificialLaptop_40x40','SpecificArtificialRepeater_40x40','SpecificArtificialRouterEmpty_40x40','SpecificArtificialRouter_40x40','SpecificArtificialServer_40x40','SpecificArtificialSwitchEmpty_40x40','SpecificArtificialSwitch_40x40','SpecificArtificialWorkstation_40x40','SpecificComponentBoxIR8340','SpecificIE3400','Specific_IR1101'){ $PROT["ComponentBox\$n.png"]=1 }
foreach($n in 'iAccessPoint','iBridge','iCloud','iHomeRouter','iHub','iLaptop','iLightWeightAccessPoint','iLinksys','iMultiuserCloud','iRepeater','iRouter','iServer','iSwitch3560','iSwitch','iWorkstation'){ $PROT["Workspace\Logical\$n@2x.png"]=1 }

$script:made = New-Object Collections.ArrayList
function Orig-Size($rel){
  $f = Join-Path $art $rel; if(-not (Test-Path -LiteralPath $f)){ return $null }
  $i = [Drawing.Image]::FromFile($f); $s = @($i.Width,$i.Height); $i.Dispose(); $s
}

# tarjeta de modelo (estilo Card-Model de generar_dispositivos.ps1) a cualquier tamaño cuadrado
function Card-Tabler($file,$label,$icon,$accent){
  $rel = "ComponentBox\$file.png"
  if($PROT.ContainsKey($rel)){ return }
  $sz = Orig-Size $rel; if(-not $sz){ Write-Warning "no existe en el original: $rel"; return }
  $W = $sz[0]; $H = $sz[1]; if(-not $accent){ $accent = $ACC }
  $dv = New-Object Windows.Media.DrawingVisual; $dc = $dv.RenderOpen()
  $lines = @($label -split '/')
  if($W -eq $H -and $W -ge 60){
    $k = $W/128.0
    $dc.PushTransform((New-Object Windows.Media.ScaleTransform $k,$k))
    $card = Geo 'M14 4 H114 Q124 4 124 14 V114 Q124 124 114 124 H14 Q4 124 4 114 V14 Q4 4 14 4 Z'
    $dc.DrawGeometry((BrushA '#0B1F30' 40),$null,(Geo 'M14 8 H114 Q124 8 124 18 V118 Q124 128 114 128 H14 Q4 128 4 118 V18 Q4 8 14 8 Z'))
    $dc.DrawGeometry((GradV '#F6F9FC' '#DCE5EE'),(New-Object Windows.Media.Pen (Brush '#B7C6D5'),2.5),$card)
    $dc.DrawGeometry($null,(New-Object Windows.Media.Pen (Brush '#FFFFFF'),1.6),(Geo 'M10 16 Q10 8 18 8 H110 Q118 8 118 16'))
    $gh = if($lines.Count -gt 1){ 64 } else { 72 }
    Draw-Glyph $dc $icon 20 12 88 $gh 1.9 $MAIN $accent $FILLC $true
    if($lines.Count -gt 1){
      $t1 = Make-Text $lines[0] 22 $MAIN 108; $t2 = Make-Text $lines[1] 19 $MAIN 108
      $tot = $t1.Height + $t2.Height - 4; $top = [Math]::Max(75,101 - $tot/2)
      $dc.DrawText($t1,(New-Object Windows.Point 64,$top)); $dc.DrawText($t2,(New-Object Windows.Point 64,($top + $t1.Height - 4)))
    } else {
      $t1 = Make-Text $lines[0] 26 $MAIN 108
      $dc.DrawText($t1,(New-Object Windows.Point 64,(104 - $t1.Height/2)))
    }
    $dc.Pop()
  } else {
    # 40x40 y similares: tarjeta pequeña con glifo arriba y texto abajo
    $dc.DrawGeometry((GradV '#F6F9FC' '#DCE5EE'),(New-Object Windows.Media.Pen (Brush '#B7C6D5'),1),(Geo ("M{0} 1 H{1} Q{2} 1 {2} {0} V{1} Q{2} {2} {1} {2} H{0} Q1 {2} 1 {1} V{0} Q1 1 {0} 1 Z" -f 4,($W-4),($W-1))))
    $tf = ($lines -join ' ')
    $ty = Make-Text $tf 9 $MAIN ($W-4)
    Draw-Glyph $dc $icon 4 3 ($W-8) ($H-9-$ty.Height) 2.2 $MAIN $accent $FILLC $false
    $dc.DrawText($ty,(New-Object Windows.Point ($W/2),($H-$ty.Height-1)))
  }
  $dc.Close()
  Save-Visual $dv $W $H (Join-Path $out $rel)
  [void]$script:made.Add($rel)
}
# categorías group2/group3 (+_on) como en generar_dispositivos.ps1
function Cat-Tabler($base,$icon){
  foreach($on in @($false,$true)){
    $name = if($on){ "${base}_on" } else { $base }; $rel = "ComponentBox\$name.png"
    if($PROT.ContainsKey($rel)){ continue }
    $sz = Orig-Size $rel; if(-not $sz){ Write-Warning "no existe: $rel"; continue }
    $dv = New-Object Windows.Media.DrawingVisual; $dc = $dv.RenderOpen()
    if($on){ $dc.DrawGeometry((Brush '#BDEFFF'),(New-Object Windows.Media.Pen (Brush '#0B1620'),4),(Geo 'M12 2 H116 Q126 2 126 12 V116 Q126 126 116 126 H12 Q2 126 2 116 V12 Q2 2 12 2 Z')) }
    Draw-Glyph $dc $icon 16 16 96 96 1.9 $MAIN $ACC $FILLC $true
    $dc.Close(); Save-Visual $dv $sz[0] $sz[1] (Join-Path $out $rel); [void]$script:made.Add($rel)
  }
}
# iconos de 25x25: solo glifo
function Mini-Tabler($file,$icon){
  $rel = "ComponentBox\$file.png"; if($PROT.ContainsKey($rel)){ return }
  $sz = Orig-Size $rel; if(-not $sz){ Write-Warning "no existe: $rel"; return }
  $dv = New-Object Windows.Media.DrawingVisual; $dc = $dv.RenderOpen()
  Draw-Glyph $dc $icon 1 1 ($sz[0]-2) ($sz[1]-2) 2.1 $MAIN $ACC $FILLC $false
  $dc.Close(); Save-Visual $dv $sz[0] $sz[1] (Join-Path $out $rel); [void]$script:made.Add($rel)
}
# vista lógica: glifo sin tarjeta, fondo claro, relleno #BFF0FA
function Logical-Tabler($file,$icon,$accent){
  $rel = "Workspace\Logical\$file.png"
  if($PROT.ContainsKey($rel)){ return }
  $sz = Orig-Size $rel; if(-not $sz){ Write-Warning "no existe: $rel"; return }
  if(-not $accent){ $accent = $ACC }
  $dv = New-Object Windows.Media.DrawingVisual; $dc = $dv.RenderOpen()
  Draw-Glyph $dc $icon 2 2 ($sz[0]-4) ($sz[1]-4) 1.9 $MAIN $accent $FILLL $true
  $dc.Close(); Save-Visual $dv $sz[0] $sz[1] (Join-Path $out $rel); [void]$script:made.Add($rel)
}

# ============ tabla de ComponentBox: archivo, etiqueta ('/' = salto de línea), icono Tabler, acento opcional ============
$RED='#D93B3B'; $ORG='#E8821E'; $GRN='#2FAE3E'; $BLU='#1F6FEB'; $PUR='#7B3FB5'; $CYA='#00A9D6'; $BLK='#33414F'; $OLV='#7A7A1A'
$box = @(
  @('AP-PT','AP-PT','wifi'), @('AP-PT-A','AP-PT-A','wifi'), @('AP-PT-AC','AP-PT-AC','wifi'), @('AP-PT-N','AP-PT-N','wifi'), @('LAP-PT','LAP-PT','access-point'),
  @('Specific3702i_APicon','3702i','access-point'), @('Specific3504_40x40','3504','topology-star-3'), @('Specific2504_40x40','2504','topology-star-3'),
  @('SpecificWLC_40x40','WLC','topology-star-3'), @('NetworkController','Network/Controller','sitemap'),
  @('CoaxialSplitter','Coaxial/Splitter','arrows-split-2'), @('DataHistorianComponentBox','Data/Historian','database'),
  @('IE2000_ComponentBox','IE 2000','switch-horizontal'), @('Specific_ComponentBox_IE9320','IE-9320','switch-horizontal'),
  @('Sniffer_Specific40x40','Sniffer','zoom-scan'), @('Specific819_40x40','819','router'), @('SpecificDevices_1240','1240','router'),
  @('SpecificAnalogPhone_40x40','Phone','phone'), @('SpecificIPPhone_40x40','IP Phone','device-landline-phone'), @('SpecificHomeVoip_40x40','VoIP/Device','phone-call'),
  @('SpecificArtificialPda_40x40','Smart/Phone','device-mobile'), @('SpecificArtificialTabletPC_40x40','Tablet','device-tablet'), @('SpecificArtificialTV_40x40','TV','device-tv'),
  @('SpecificArtificialPrinter_40x40','Printer','printer'), @('SpecificArtificialWiredEndDevice_40x40','Generic/Wired','network'), @('SpecificArtificialWirelessEndDevice_40x40','Generic/Wireless','broadcast'),
  @('SpecificArtificialCable_40x40','Cable','router'), @('SpecificArtificialDSL_40x40','DSL','router'), @('SpecificCable-Modem_40x40','Cable/Modem','router'), @('SpecificDSL-Modem_40x40','DSL/Modem','router'),
  @('SpecificCellTower_40x40','Cell/Tower','building-broadcast-tower'), @('SpecificHomeGateway_40x40','Home/Gateway','home'), @('SpecificHomeRouter_40x40','Home/Router','router'), @('SpecificLinksys_40x40','WRT300N','router'),
  @('SpecificMeraki','Meraki','cloud-network'), @('SpecificMerakiServer','Meraki/Server','server-cog'), @('SpecificMultiuser','Multiuser','users-group'),
  @('SpecificASA5505','ASA/5505','shield-lock'), @('SpecificASA5506','ASA/5506','shield-lock'), @('SpecificISA3000','ISA 3000','shield-lock'), @('SpecificCyberObserver','Cyber/Observer','eye'),
  @('SpecificIoE_40x40','IoE','cpu'), @('SpecificThing_40x40','Thing','puzzle'), @('SpecificIoEComponent_40x40','Thing','puzzle'), @('SpecificMCU_40x40','MCU/Board','cpu'), @('SpecificSBC_40x40','SBC/Board','cpu-2'),
  @('SpecificPLC_40x40','PLC','server-cog'), @('SpecificProfinetController_40x40','Profinet/Controller','topology-bus'), @('SpecificProfinetIO_40x40','Profinet/IO','topology-ring'),
  @('SpecificServerCO _40x40','CO/Server','server-2'),
  @('SpecificPatchPanel_40x40','Patch/Panel','panel3'), @('SpecificPatchPanelCoax_40x40','Patch/Coax','panel3',$BLU), @('SpecificPatchPanelCopper_40x40','Patch/Copper','panel3',$ORG), @('SpecificPatchPanelFiber_40x40','Patch/Fiber','panel3',$PUR),
  @('SpecificWallMount_40x40','Wall/Mount','outlet'), @('SpecificWallMountCoax_40x40','Wall/Coax','outlet',$BLU), @('SpecificWallMountCopper_40x40','Wall/Copper','outlet',$ORG), @('SpecificWallMountFiber_40x40','Wall/Fiber','outlet',$PUR),
  # cables
  @('SpecificAutoConnect_40x40','Auto/Connect','bolt',$ORG),
  @('SpecificConsole_40x40','Console','terminal-2',$CYA), @('SpecificConsole_EPTPM_RV_40x40','Console','terminal-2',$CYA),
  @('SpecificCopperStraight_40x40','Copper/Straight','plug-connected',$BLK), @('SpecificCopperStraight_EPTPM_RV_40x40','Copper/Straight','plug-connected',$GRN),
  @('SpecificStraightThrough_40x40','Straight/Through','plug-connected',$BLK),
  @('SpecificCrossConnect_40x40','Copper/Cross','switch-horizontal',$BLK), @('SpecificCrossConnect_EPTPM_RV_40x40','Copper/Cross','switch-horizontal',$ORG),
  @('SpecificFiber_40x40','Fiber','link',$ORG), @('SpecificFiber_EPTPM_RV_40x40','Fiber','link',$BLU), @('SpecificFiber_Multi_EPTPM_RV_40x40','Fiber/Multi','link',$BLU), @('SpecificFiber_Single_EPTPM_RV_40x40','Fiber/Single','link',$BLU),
  @('MultiMode','Multi/Mode','link',$ORG), @('SingleMode','Single/Mode','link',$ORG),
  @('SpecificCoaxial_40x40','Coaxial','plug',$BLU), @('SpecificCoaxial_EPTPM_RV_40x40','Coaxial','plug',$ORG),
  @('SpecificSerialDCE_40x40','Serial/DCE','arrows-exchange',$RED), @('SpecificSerialDCE_EPTPM_RV_40x40','Serial/DCE','arrows-exchange',$BLU),
  @('SpecificSerialDTE_40x40','Serial/DTE','arrows-exchange',$RED), @('SpecificSerialDTE_EPTPM_RV_40x40','Serial/DTE','arrows-exchange',$BLU),
  @('SpecificUSB_40x40','USB','usb',$PUR), @('SpecificUSB_EPTPM_RV_40x40','USB','usb',$BLK),
  @('SpecificPhone_40x40','Phone/Cable','phone-calling',$BLK), @('SpecificPhone_EPTPM_RV_40x40','Phone/Cable','phone-calling',$BLK),
  @('SpecificCAB-HD8_40x40','CAB-HD8','plug-connected',$GRN), @('SpecificCAB-HD8_EPTPM_RV_40x40','CAB-HD8','plug-connected',$GRN),
  @('SpecificOctal_40x40','Octal','plug-connected',$GRN),
  @('SpecificIoECustomCable_40x40','IoE/Custom','plug',$OLV), @('SpecificIoECustomCable_EPTPM_RV_40x40','IoE/Custom','plug',$OLV)
)
foreach($b in $box){ Card-Tabler $b[0] $b[1] $b[2] $b[3] }
Cat-Tabler 'group2' 'cpu'
Cat-Tabler 'group3' 'plug-connected'
# subgroup0..17 (+_on): glifo grande sin tarjeta ni texto
$subs = @{ 0='router'; 1='switch-horizontal'; 2='container'; 3='wifi'; 4='cpu'; 5='bolt'; 6='device-desktop'; 7='shield-lock'; 8='cloud'; 9='home'; 10='building-skyscraper'; 11='building-factory-2'; 12='pylon'; 13='bulb'; 14='dashboard'; 15='folder'; 16='building-community'; 17='cloud-network' }
foreach($k in 0..17){ Cat-Tabler "subgroup$k" $subs[$k] }
foreach($p in @(@('ASA','shield-lock'),@('Connections25x25','plug-connected'),@('Device-Creation','tools'),@('EndTypes25x25','device-desktop'),@('IoE25x25','cpu'),@('Switch25x25','switch-horizontal'),@('WANEmulation25x25','world'),@('Wireless25x25','wifi'),@('Multiuser','users-group'))){ Mini-Tabler $p[0] $p[1] }

# ============ vista lógica ============
$logical = @(
  @('CyberObserverLogical@2x','eye'), @('iAnalogPhone@2x','phone'), @('iASA@2x','shield-lock'), @('iCellTower@2x','building-broadcast-tower'),
  @('iCluster@2x','topology-full'), @('iCoaxialSplitter@2x','arrows-split-2'), @('iHardDrive@2x','database'), @('iHeadphone@2x','headphones'),
  @('iHeadset@2x','headset'), @('iHomeGateway@2x','home'), @('iHomeVoip@2x','phone-call'), @('iIE2000@2x','switch-horizontal'),
  @('iIoE@2x','cpu'), @('iIPPhone@2x','device-landline-phone'), @('iMicrophone@2x','microphone'), @('iModem@2x','router'),
  @('iMultiDevices@2x','stack-2'), @('iMultiuserCloudConnecting@2x','cloud-network',$ORG), @('iMultiuserCloudDisConnected@2x','cloud-off','#8A97A6'), @('iMultiuserCloudError@2x','cloud-x',$RED),
  @('iNetworkController@2x','sitemap'), @('iPatchPanelCoax@2x','panel1',$BLU), @('iPatchPanelCopper@2x','panel1',$ORG), @('iPatchPanelFiber@2x','panel1',$PUR),
  @('iPda@2x','device-mobile'), @('iPLC@2x','server-cog'), @('iPrinter@2x','printer'), @('iServerCO@2x','server-2'), @('iSniffer@2x','zoom-scan'),
  @('iTabletPC@2x','device-tablet'), @('iThing@2x','puzzle'), @('iTV@2x','device-tv'),
  @('iWallMountCoax@2x','outlet',$BLU), @('iWallMountCopper@2x','outlet',$ORG), @('iWallMountFiber@2x','outlet',$PUR),
  @('iWebcam@2x','device-computer-camera'), @('iWiredEndDevice@2x','network'), @('iWirelessEndDevice@2x','broadcast'), @('iWLC@2x','topology-star-3'),
  @('LogicalMerakiServer@2x','server-cog'), @('MerakiLogical@2x','cloud-network')
)
foreach($l in $logical){ Logical-Tabler $l[0] $l[1] $l[2] }
"Generados $($script:made.Count) iconos en $out"

# ============ hoja de contacto ============
function Contact-Sheet($rels,$path,$cols){
  $cw = 140; $ch = 156; $rows = [Math]::Ceiling($rels.Count/[double]$cols)
  $dv = New-Object Windows.Media.DrawingVisual; $dc = $dv.RenderOpen()
  $dc.DrawRectangle((Brush '#EEF0F4'),$null,(New-Object Windows.Rect 0,0,($cols*$cw),($rows*$ch)))
  $i = 0
  foreach($rel in $rels){
    $x = ($i % $cols)*$cw; $y = [Math]::Floor($i/$cols)*$ch
    $bi = New-Object Windows.Media.Imaging.BitmapImage; $bi.BeginInit(); $bi.UriSource = New-Object Uri (Join-Path $out $rel); $bi.CacheOption='OnLoad'; $bi.EndInit()
    $mx = [Math]::Max($bi.PixelWidth,$bi.PixelHeight); $s0 = if($mx -le 30){ 3 } elseif($mx -le 64){ 2 } else { 1 }; $s = [Math]::Min($s0,[Math]::Min(128.0/$bi.PixelWidth,128.0/$bi.PixelHeight))
    $iw = $bi.PixelWidth*$s; $ih = $bi.PixelHeight*$s
    $ox = $x + ($cw-$iw)/2; $oy = $y + 4 + (128-$ih)/2
    if($rel -like 'Workspace*'){ $dc.DrawRectangle((Brush '#FFFFFF'),$null,(New-Object Windows.Rect ($ox-2),($oy-2),($iw+4),($ih+4))) }
    $dc.DrawImage($bi,(New-Object Windows.Rect $ox,$oy,$iw,$ih))
    $nm = [IO.Path]::GetFileNameWithoutExtension($rel) -replace '^Specific|_40x40$',''
    $ft = New-Object Windows.Media.FormattedText $nm,$INV,([Windows.FlowDirection]::LeftToRight),(New-Object Windows.Media.Typeface 'Segoe UI'),10,(Brush '#33414F'),1.0
    $ft.TextAlignment='Center'; $ft.MaxTextWidth = $cw-4
    $dc.DrawText($ft,(New-Object Windows.Point ($x+2),($y+136)))
    $i++
  }
  $dc.Close(); Save-Visual $dv ($cols*$cw) ($rows*$ch) $path
}
$all = @($script:made)
Contact-Sheet $all (Join-Path $here 'hoja_ii.png') 9
$sg = @($all | ?{ $_ -like 'ComponentBox\subgroup*' }); Contact-Sheet $sg (Join-Path $here 'hoja_subgroups.png') 12
$cb = @($all | ?{ $_ -like 'ComponentBox*' -and $_ -notlike 'ComponentBox\subgroup*' }); $lg = @($all | ?{ $_ -like 'Workspace*' })
$n1 = [Math]::Ceiling($cb.Count/2.0)
Contact-Sheet @($cb[0..($n1-1)]) (Join-Path $here 'hoja_ii_p1.png') 8
Contact-Sheet @($cb[$n1..($cb.Count-1)]) (Join-Path $here 'hoja_ii_p2.png') 8
Contact-Sheet $lg (Join-Path $here 'hoja_ii_p3.png') 8
$all | Set-Content -Encoding UTF8 (Join-Path $here 'manifest.txt')
