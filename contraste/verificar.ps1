<#
  verificar.ps1 - razón de contraste WCAG 2.1 de cada par de colores usado en las mejoras.
  Falla (exit 1) si algún par obligatorio no llega a su mínimo:  texto 4.5:1  |  gráficos e iconos 3:1.
  Los pares "info" son decorativos (bordes, estados desactivados) y solo se informan.
#>
function Lin($c){ $c = $c/255.0; if($c -le 0.03928){ $c/12.92 } else { [Math]::Pow(($c+0.055)/1.055,2.4) } }
function Lum($hex){ $h=$hex.TrimStart('#'); $r=[Convert]::ToInt32($h.Substring(0,2),16);$g=[Convert]::ToInt32($h.Substring(2,2),16);$b=[Convert]::ToInt32($h.Substring(4,2),16)
  0.2126*(Lin $r)+0.7152*(Lin $g)+0.0722*(Lin $b) }
function Ratio($a,$b){ $l1=Lum $a; $l2=Lum $b; if($l1 -lt $l2){ $t=$l1;$l1=$l2;$l2=$t }; ($l1+0.05)/($l2+0.05) }

# tipo: T = texto (4.5), G = gráfico/icono (3), I = info
$pares = @(
 @('Icono barra: trazo principal sobre barra blanca',   '#1B3A57','#FFFFFF','T'),
 @('Icono barra: trazo sobre barra gris claro',         '#1B3A57','#F0F0F0','T'),
 @('Icono barra: desactivado (informativo)',            '#8798AA','#FFFFFF','I'),
 @('Tarjeta modelo: nombre sobre fondo claro superior', '#1B3A57','#F6F9FC','T'),
 @('Tarjeta modelo: nombre sobre fondo claro inferior', '#1B3A57','#DCE5EE','T'),
 @('Tarjeta modelo: borde sobre fondo (decorativo)',    '#B7C6D5','#F6F9FC','I'),
 @('Glifo router: cuerpo oscuro sobre tarjeta',         '#1E92B3','#F6F9FC','G'),
 @('Glifo router: cuerpo inferior sobre tarjeta',       '#0D6C8C','#DCE5EE','G'),
 @('Glifo router: flechas blancas sobre su contorno oscuro', '#FFFFFF','#0B4F68','G'),
 @('Tooltip: texto sobre tarjeta oscura',               '#E7EEF5','#14202E','T'),
 @('Tooltip: borde acento sobre tarjeta',               '#4CC3E0','#14202E','G'),
 @('Categoria activa: borde sobre fondo celeste',       '#0B1620','#BDEFFF','G'),
 @('Asistente (claro): texto sobre fondo',              '#122030','#EEF2F6','T'),
 @('Asistente (claro): texto atenuado sobre tarjeta',   '#566678','#FFFFFF','T'),
 @('Asistente (claro): acento sobre tarjeta',           '#0A6C88','#FFFFFF','T'),
 @('Asistente (claro): texto sobre boton acento',       '#FFFFFF','#0A6C88','T'),
 @('Asistente (claro): ok (verde) sobre tarjeta',       '#1F7A44','#FFFFFF','T'),
 @('Asistente (claro): error (rojo) sobre tarjeta',     '#B42318','#FFFFFF','T'),
 @('Asistente (oscuro): texto sobre fondo',             '#E7EEF5','#0C131B','T'),
 @('Asistente (oscuro): texto atenuado sobre tarjeta',  '#94A4B5','#141E29','T'),
 @('Asistente (oscuro): acento sobre tarjeta',          '#4CC3E0','#141E29','T'),
 @('Asistente (oscuro): texto sobre boton acento',      '#052029','#4CC3E0','T'),
 @('Asistente (oscuro): ok (verde) sobre tarjeta',      '#5FD18D','#141E29','T'),
 @('Asistente (oscuro): error (rojo) sobre tarjeta',    '#FF8A80','#141E29','T')
)
$fallos = 0
foreach($p in $pares){
  $r = Ratio $p[1] $p[2]; $min = switch($p[3]){ 'T'{4.5} 'G'{3.0} default{0} }
  $estado = if($p[3] -eq 'I'){ 'info' } elseif($r -ge $min){ 'OK  ' } else { 'FALLA'; $fallos++ }
  '{0}  {1,5:N2}:1  (min {2,3})  {3}' -f $estado,$r,$min,$p[0]
}
if($fallos){ "`n$fallos par(es) por debajo del minimo."; exit 1 } else { "`nTodos los pares obligatorios cumplen WCAG 2.1 AA." }
