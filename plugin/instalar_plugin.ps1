param([ValidateSet('instalar','quitar')][string]$Accion='instalar')
$ErrorActionPreference='Stop'
$bin='C:\Program Files\Cisco Packet Tracer 9.0.1\bin\generic'
$log=Join-Path $PSScriptRoot 'instalacion_plugin.log'
function L($m){ "$(Get-Date -Format 'HH:mm:ss') $m" | Out-File $log -Append -Encoding utf8 }
$id=[Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if(-not $id.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){ L 'ERROR: hace falta administrador'; exit 1 }
if($Accion -eq 'quitar'){ if(Test-Path $bin){ Remove-Item $bin -Recurse -Force; L 'plugin quitado (carpeta bin\generic borrada)' } else { L 'no había plugin' }; exit 0 }
New-Item -ItemType Directory -Force $bin | Out-Null
Copy-Item (Join-Path $PSScriptRoot 'salida\generic\ptstyle.dll') $bin -Force
L "plugin instalado en $bin"
