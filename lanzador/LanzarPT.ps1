<#
  LanzarPT.ps1 - abre Packet Tracer con escala ajustada, scroll suave y tooltips modernos.
  Uso:  powershell -ExecutionPolicy Bypass -File LanzarPT.ps1 [-Proyecto ruta.pkt] [-Escala 0.9] [-Tau 60]
                                                            [-SinSuavizador] [-SinTooltips] [-Reiniciar]
  No modifica Packet Tracer: solo le pasa variables de entorno de Qt y arranca los ayudantes.
  (Medido: el modo oscuro de Qt y el estilo Fusion no cambian la ventana de PT, por eso ya no se ofrecen.)
#>
param(
  [string]$Proyecto = $env:PT_BASE_PKT,   # .pkt que se abre al iniciar (opcional)
  [double]$Escala = 0.9,          # multiplica la escala de Windows: 0.9 (por defecto) = 1.125 reales en una pantalla al 125%. 1.0 = sin cambio
  [double]$Tau = 60,              # suavidad del scroll en ms (menor = mas directo)
  [switch]$SinSuavizador,
  [switch]$SinTooltips,
  [switch]$SinPlugin,             # modo seguro: abre PT sin el plugin de estilos
  [switch]$Reiniciar
)
$pt   = 'C:\Program Files\Cisco Packet Tracer 9.0.1\bin\PacketTracer.exe'
$raiz = Split-Path $PSScriptRoot -Parent
$sup  = Join-Path $raiz 'suavizador\SuavizadorRueda.exe'
$tip  = Join-Path $raiz 'tooltips\TooltipsPT.exe'
if (-not (Test-Path $pt)) { throw "No se encontró Packet Tracer en $pt" }

if (Get-Process PacketTracer -ErrorAction SilentlyContinue) {
  if ($Reiniciar) {
    # cierre ordenado (así PT guarda sus preferencias, incluida la aceptación del módulo MCP); si no cierra en 12 s, se fuerza
    Get-Process PacketTracer | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { [void]$_.CloseMainWindow() }
    $t = 0; while ((Get-Process PacketTracer -ErrorAction SilentlyContinue) -and $t -lt 12) { Start-Sleep -Seconds 1; $t++ }
    Get-Process PacketTracer -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 2
  }
  else { Write-Warning 'Packet Tracer ya está abierto. Ciérralo (guarda antes) o usa -Reiniciar para aplicar la escala.' }
}

# DLL del plugin compilada mientras PT estaba abierto: se instala ahora, antes de arrancar
$pendiente = Join-Path $raiz 'plugin\salida\pendiente\ptstyle.dll'
if (Test-Path $pendiente) { try { Copy-Item $pendiente (Join-Path $raiz 'plugin\salida\generic\ptstyle.dll') -Force -ErrorAction Stop; Remove-Item $pendiente -Force; Write-Host 'Plugin actualizado.' } catch { Write-Warning 'No se pudo actualizar el plugin (¿sigue en uso?).' } }
# asistente de escenarios anterior (proceso oculto): se cierra para que el panel arranque el de la versión actual
$sj = Join-Path $raiz 'escenarios\servidor.json'
if ((Test-Path $sj) -and -not (Get-Process PacketTracer -ErrorAction SilentlyContinue)) {
  try { $pidAsist = (Get-Content $sj -Raw | ConvertFrom-Json).pid; if ($pidAsist) { Stop-Process -Id $pidAsist -Force -ErrorAction SilentlyContinue } } catch {}
  Remove-Item $sj -Force -ErrorAction SilentlyContinue
}
$env:QT_SCALE_FACTOR_ROUNDING_POLICY = 'PassThrough'
# Escala real = escala de Windows x -Escala, con QT_SCREEN_SCALE_FACTORS (verificado: con 1.125 la pizarra gana 18% de alto y la tabla de PDU cabe entera).
Remove-Item Env:QT_SCALE_FACTOR -ErrorAction SilentlyContinue
$dpiWin = try { [double](Get-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics' -ErrorAction Stop).AppliedDPI / 96.0 } catch { 1.25 }
if ($dpiWin -lt 1) { $dpiWin = 1.25 }
if ($Escala -ne 1) { $env:QT_SCREEN_SCALE_FACTORS = ([string][math]::Round($dpiWin * $Escala, 4)).Replace(',', '.') } else { Remove-Item Env:QT_SCREEN_SCALE_FACTORS -ErrorAction SilentlyContinue }
# plugin de estilos (Qt): QT_PLUGIN_PATH apunta a plugin\salida (generic\ptstyle.dll); se pasa solo si no se pidió modo seguro
$dllPlugin = Join-Path $raiz 'plugin\salida\generic\ptstyle.dll'
if (-not $SinPlugin -and (Test-Path $dllPlugin)) {
  $env:QT_QPA_GENERIC_PLUGINS = 'ptstyle'
  $env:QT_PLUGIN_PATH = Join-Path $raiz 'plugin\salida'
  $env:PTSTYLE_DIR = Join-Path $raiz 'plugin\src'
  $env:PTSTYLE_ESCENARIOS = Join-Path $raiz 'escenarios\LanzarEscenarios.ps1'
} else { 'QT_QPA_GENERIC_PLUGINS','QT_PLUGIN_PATH','PTSTYLE_DIR','PTSTYLE_ESCENARIOS' | ForEach-Object { Remove-Item "Env:$_" -ErrorAction SilentlyContinue } }
function Iniciar-Ayudante($exe, $argumentos) {
  $nombre = [IO.Path]::GetFileNameWithoutExtension($exe)
  if ((Test-Path $exe) -and -not (Get-Process $nombre -ErrorAction SilentlyContinue)) { Start-Process $exe -ArgumentList $argumentos }
}
# con el plugin activo el scroll y el zoom suaves ya van dentro de PT: el suavizador externo se pisaría con él (solo se usa en modo seguro)
if (-not $SinSuavizador -and ($SinPlugin -or -not (Test-Path $dllPlugin))) { Iniciar-Ayudante $sup @('--follow','--hz','144','--tau',$Tau) }
if (-not $SinTooltips)   { Iniciar-Ayudante $tip @('--follow') }

$arg = @(); if ($Proyecto -and (Test-Path $Proyecto)) { $arg += "`"$Proyecto`"" }
Start-Process $pt -ArgumentList $arg -WorkingDirectory (Split-Path $pt)
Write-Host "Packet Tracer iniciado (escala x$Escala, suavizador=$(-not $SinSuavizador), tooltips=$(-not $SinTooltips))."
