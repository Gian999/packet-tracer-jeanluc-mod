<#
  obtener_qt.ps1 - descarga el SDK de Qt 6.8.3 (solo qtbase, MSVC 2022 x64) en plugin\Qt con aqtinstall.
  Requiere uv (https://docs.astral.sh/uv/). Ocupa unos 0,5 GB.
#>
$destino = Join-Path $PSScriptRoot 'Qt'
& uvx --python 3.12 --from aqtinstall aqt install-qt windows desktop 6.8.3 win64_msvc2022_64 -O $destino --archives qtbase
'Qt listo en ' + $destino