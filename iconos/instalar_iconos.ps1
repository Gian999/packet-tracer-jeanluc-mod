<#
  instalar_iconos.ps1  - copia el set nuevo de iconos a la carpeta art de Packet Tracer. REQUIERE ADMINISTRADOR.
  restaurar_iconos.ps1 - devuelve los originales desde art_backup.
  Los dos escriben un registro en iconos\instalacion.log
#>
param([ValidateSet('instalar','restaurar')][string]$Accion = 'instalar', [string]$Subcarpeta = '')
$ErrorActionPreference = 'Stop'
$art   = 'C:\Program Files\Cisco Packet Tracer 9.0.1\art'
$nuevo = Join-Path $PSScriptRoot 'nuevo'
$bk    = Join-Path $PSScriptRoot 'art_backup'
$log   = Join-Path $PSScriptRoot 'instalacion.log'
function L($m){ "$(Get-Date -Format 'HH:mm:ss') $m" | Tee-Object -FilePath $log -Append }

$id = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $id.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { L 'ERROR: hace falta administrador'; exit 1 }
if (-not (Test-Path $bk)) { L 'ERROR: no existe art_backup, no se toca nada'; exit 1 }

$src = if ($Accion -eq 'instalar') { $nuevo } else { $bk }
$n = 0
foreach ($f in Get-ChildItem $src -Recurse -File) {
  $rel = $f.FullName.Substring($src.Length + 1)
  if ($Subcarpeta -and -not $rel.StartsWith($Subcarpeta + '\')) { continue }
  $dst = Join-Path $art $rel
  if ($Accion -eq 'instalar' -and -not (Test-Path $dst)) { L "OMITIDO (no existe en art): $rel"; continue }
  Copy-Item $f.FullName $dst -Force
  $n++
}
L "$Accion terminado: $n archivos copiados"
