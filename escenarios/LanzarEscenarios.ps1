<#
  LanzarEscenarios.ps1 - abre el asistente PT Escenarios (servidor local + navegador).
  Requiere Packet Tracer abierto con la extensión MCP activa (puente de archivos).
  Uso: powershell -ExecutionPolicy Bypass -File LanzarEscenarios.ps1
#>
param([switch]$SinNavegador)
$app = Join-Path $PSScriptRoot 'app.py'
Write-Host 'PT Escenarios: iniciando... (cierra esta ventana para detenerlo)'
if ($SinNavegador) { & uv run --no-project --python 3.15 $app --no-browser } else { & uv run --no-project --python 3.15 $app }
