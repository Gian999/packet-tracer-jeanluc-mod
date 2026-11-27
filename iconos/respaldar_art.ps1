<#
  respaldar_art.ps1 - copia la carpeta art de TU instalación de Packet Tracer a iconos\art_backup (una sola vez).
  instalar_iconos.ps1 -Accion restaurar devuelve los originales desde ahí. NO subas art_backup a GitHub: son archivos de Cisco.
#>
$art = 'C:\Program Files\Cisco Packet Tracer 9.0.1\art'
$bk  = Join-Path $PSScriptRoot 'art_backup'
if (-not (Test-Path $art)) { throw "No se encontró $art" }
if (Test-Path $bk) { 'art_backup ya existe: no se vuelve a copiar'; return }
Copy-Item $art $bk -Recurse
'Respaldo creado: {0} archivos' -f (Get-ChildItem $bk -Recurse -File | Measure-Object).Count