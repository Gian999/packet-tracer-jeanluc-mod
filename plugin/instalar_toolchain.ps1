<#
  instalar_toolchain.ps1 - instala (como administrador) las Visual Studio 2022 Build Tools con el componente de C++ de escritorio,
  usando el instalador oficial (descargas\vs_BuildTools.exe, firma Microsoft verificada). winget no funciona en este Windows.
  Registro en plugin\toolchain.log. Se puede desinstalar después desde "Aplicaciones y características".
#>
$log = Join-Path $PSScriptRoot 'toolchain.log'
function L($m){ "$(Get-Date -Format 'HH:mm:ss') $m" | Out-File -FilePath $log -Append -Encoding utf8 }
$id = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $id.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { L 'ERROR: hace falta administrador'; exit 1 }
$exe = Join-Path $PSScriptRoot 'descargas\vs_BuildTools.exe'
if (-not (Test-Path $exe)) {                       # instalador oficial de Microsoft; se comprueba su firma antes de ejecutarlo
  New-Item -ItemType Directory -Force (Split-Path $exe) | Out-Null
  & curl.exe -L --fail --silent --show-error -o $exe 'https://aka.ms/vs/17/release/vs_BuildTools.exe'
}
$sig = Get-AuthenticodeSignature $exe
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Microsoft Corporation') { L "ERROR: firma no válida ($($sig.Status))"; exit 1 }
L 'inicio: vs_BuildTools.exe --quiet --add VCTools (+Windows SDK recomendado)'
$p = Start-Process $exe -Wait -PassThru -ArgumentList '--quiet','--wait','--norestart','--nocache','--add','Microsoft.VisualStudio.Workload.VCTools','--includeRecommended'
L "fin: código de salida $($p.ExitCode)   (0 = correcto, 3010 = correcto pero pide reiniciar)"
$cl = Get-ChildItem 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Tools\MSVC' -Directory -ErrorAction SilentlyContinue | Select-Object -Last 1
if ($cl) { L "MSVC instalado: $($cl.FullName)" } else { L 'MSVC no encontrado tras la instalación' }
$sdk = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\Lib' -Directory -ErrorAction SilentlyContinue | Select-Object -Last 1
if ($sdk) { L "Windows SDK: $($sdk.Name)" } else { L 'Windows SDK no encontrado' }
