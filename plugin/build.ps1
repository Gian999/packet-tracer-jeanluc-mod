<#
  build.ps1 - compila plugin\src\ptstyle.cpp con MSVC y el SDK de Qt 6.8.3 (plugin\Qt). Salida: plugin\salida\generic\ptstyle.dll (+ptstyle.qss)
  Uso: powershell -ExecutionPolicy Bypass -File build.ps1
#>
$ErrorActionPreference = 'Stop'
$raiz = $PSScriptRoot
$qt   = Join-Path $raiz 'Qt\6.8.3\msvc2022_64'
$src  = Join-Path $raiz 'src'
$obj  = Join-Path $raiz 'obj'
$out  = Join-Path $raiz 'salida\generic'
$pend = Join-Path $raiz 'salida\pendiente'
New-Item -ItemType Directory -Force $obj, $out, $pend | Out-Null

$vcvars = Get-ChildItem 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $vcvars) { throw 'No se encontró vcvars64.bat: las Build Tools de Visual Studio no están instaladas todavía.' }
if (-not (Test-Path "$qt\bin\moc.exe")) { throw "No se encontró moc.exe en $qt\bin" }

$cmd = @"
call "$($vcvars.FullName)" >nul
cd /d "$obj"
"$qt\bin\moc.exe" -DQT_PLUGIN -DQT_WIDGETS_LIB -DQT_GUI_LIB -DQT_CORE_LIB -I "$src" -I "$qt\include" -I "$qt\include\QtCore" -I "$qt\include\QtGui" -I "$qt\include\QtWidgets" -I "$qt\include\QtNetwork" "$src\ptstyle.cpp" -o "$obj\ptstyle.moc" || exit /b 1
cl /nologo /LD /MD /O2 /std:c++17 /EHsc /permissive- /Zc:__cplusplus /Zc:externConstexpr /Zc:inline /Zc:strictStrings /Zc:throwingNew /Zc:referenceBinding /utf-8 /DNDEBUG /DQT_NO_DEBUG /DQT_PLUGIN /DQT_WIDGETS_LIB /DQT_GUI_LIB /DQT_CORE_LIB /DUNICODE /D_UNICODE /DWIN32_LEAN_AND_MEAN ^
   /I"$obj" /I"$src" /I"$qt\include" /I"$qt\include\QtCore" /I"$qt\include\QtGui" /I"$qt\include\QtWidgets" /I"$qt\include\QtNetwork" ^
   "$src\ptstyle.cpp" /Fe:"$pend\ptstyle.dll" /link /LIBPATH:"$qt\lib" Qt6Core.lib Qt6Gui.lib Qt6Widgets.lib Qt6Network.lib user32.lib || exit /b 2
"@
$bat = Join-Path $obj 'build.bat'
Set-Content $bat $cmd -Encoding ASCII
& cmd /c $bat
if ($LASTEXITCODE -ne 0) { throw "falló la compilación (código $LASTEXITCODE)" }
Copy-Item (Join-Path $src 'ptstyle.qss') (Join-Path $out 'ptstyle.qss') -Force
try { Copy-Item (Join-Path $pend 'ptstyle.dll') (Join-Path $out 'ptstyle.dll') -Force -ErrorAction Stop; Remove-Item (Join-Path $pend 'ptstyle.dll') -Force; "instalada en salida\generic" }
catch { "DLL en uso (PT abierto): queda en salida\pendiente y se instala sola en el próximo inicio de LanzarPT.ps1" }
"OK: compilado ($([math]::Round((Get-ChildItem $pend,$out -Filter ptstyle.dll | Sort LastWriteTime | Select -Last 1).Length/1KB)) KB)"
