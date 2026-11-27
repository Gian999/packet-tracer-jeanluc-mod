<#
  compilar_ayudantes.ps1 - compila con el csc.exe de .NET Framework 4 (incluido en Windows) los dos programas auxiliares:
    suavizador\SuavizadorRueda.exe  (scroll suave por gancho de ratón; solo para el modo seguro sin plugin)
    tooltips\TooltipsPT.exe         (tooltips con tarjeta moderna)
  y la herramienta de prueba suavizador\WheelTest.exe.
#>
$fw  = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$raiz = $PSScriptRoot
& "$fw\csc.exe" /nologo /target:winexe /optimize+ /out:"$raiz\suavizador\SuavizadorRueda.exe" "/r:$fw\WPF\UIAutomationClient.dll" "/r:$fw\WPF\UIAutomationTypes.dll" "/r:$fw\WPF\WindowsBase.dll" "$raiz\suavizador\SuavizadorRueda.cs"
& "$fw\csc.exe" /nologo /out:"$raiz\suavizador\WheelTest.exe" "$raiz\suavizador\WheelTest.cs"
& "$fw\csc.exe" /nologo /target:winexe /optimize+ /out:"$raiz\tooltips\TooltipsPT.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll "$raiz\tooltips\TooltipsPT.cs"
'Ayudantes compilados.'