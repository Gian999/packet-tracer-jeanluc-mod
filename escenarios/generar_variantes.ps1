<#
  generar_variantes.ps1 - usa el asistente (PT Escenarios, ya en marcha) para aplicar, VERIFICAR y guardar cada variante como .pkt,
  y al final restaura la base entregable (RIPv2 + SSH) y la vuelve a guardar sobre red_base.pkt.
  Solo guarda una variante si su verificación sale correcta. Registro en escenarios\variantes.log
  Uso: powershell -ExecutionPolicy Bypass -File generar_variantes.ps1 -Puerto 57372
#>
param([Parameter(Mandatory)][int]$Puerto, [string]$Solo = '')   # -Solo 'Telnet+SSH' genera únicamente las variantes cuyo nombre lo contiene
$base = "http://127.0.0.1:$Puerto"
$log  = Join-Path $PSScriptRoot 'variantes.log'
function L($m){ $s = "$(Get-Date -Format 'HH:mm:ss') $m"; $s | Out-File $log -Append -Encoding utf8; $s }
$html = (Invoke-WebRequest "$base/" -UseBasicParsing).Content
$tok  = [regex]::Match($html, 'const TOKEN = "([^"]+)"').Groups[1].Value
$h    = @{ 'X-Token' = $tok }
function Post($ruta, $obj){ Invoke-RestMethod "$base$ruta" -Method Post -Headers $h -Body ($obj | ConvertTo-Json -Compress) -ContentType 'application/json' }
function Esperar($max = 200){
  $desde = 0
  for($i = 0; $i -lt $max; $i++){
    Start-Sleep -Seconds 3
    $j = Invoke-RestMethod "$base/api/job?desde=$desde" -Headers $h; $desde = $j.next
    foreach($l in $j.log){ if($l.kind -eq 'error'){ L ("   ! {0} {1}" -f $l.device,$l.msg) } }
    if(-not $j.running){ return $j.result }
  }
  throw 'tiempo agotado esperando al asistente'
}
$combos = @(
  @{ n='escenario_Estatico_SSH';          c=@{enrutamiento='static'; acceso='ssh';    alcance='norte'; blockfor=$true; simulacion=$false} },
  @{ n='escenario_Estatico+RIP_SSH';      c=@{enrutamiento='both';   acceso='ssh';    alcance='norte'; blockfor=$true; simulacion=$false} },
  @{ n='escenario_RIPv2_Telnet_norte';    c=@{enrutamiento='rip';    acceso='telnet'; alcance='norte'; blockfor=$true; simulacion=$false} },
  @{ n='escenario_RIPv2_Telnet+SSH_norte';c=@{enrutamiento='rip';    acceso='ambos';  alcance='norte'; blockfor=$true; simulacion=$false} },
  @{ n='escenario_Estatico_Telnet+SSH_norte'; c=@{enrutamiento='static'; acceso='ambos'; alcance='norte'; blockfor=$true; simulacion=$false} }
)
foreach($v in $combos){
  if($Solo -and $v.n -notlike "*$Solo*"){ continue }
  L "=== $($v.n) ==="
  Post '/api/aplicar' $v.c | Out-Null; $r = Esperar
  if(-not $r.ok){ L "   aplicar con fallos, NO se guarda"; continue }
  Start-Sleep -Seconds 20                                   # convergencia de RIP
  Post '/api/verificar' @{} | Out-Null; $r = Esperar
  $malos = @($r.checks | Where-Object { -not $_.ok })
  if($malos.Count){ L ("   verificación con {0} fallo(s): {1}" -f $malos.Count, (($malos | ForEach-Object { $_.nombre }) -join '; ')); continue }
  Post '/api/guardar' @{ nombre = $v.n } | Out-Null; $r = Esperar
  L ("   guardado: ok={0} archivo={1}" -f $r.ok, $r.archivo)
}
L '=== restaurando la base (RIPv2 + SSH) ==='
Post '/api/restaurar' @{} | Out-Null; $r = Esperar; L "   restaurar ok=$($r.ok)"
Start-Sleep -Seconds 25
Post '/api/verificar' @{} | Out-Null; $r = Esperar; L "   verificación de la base ok=$($r.ok)"
if($r.ok){ Post '/api/guardar' @{ nombre='red_base.pkt'; base=$true } | Out-Null; $r = Esperar; L ("   base guardada: ok={0} archivo={1}" -f $r.ok,$r.archivo) }
else { L '   la base NO verificó: no se sobrescribe red_base.pkt' }
L 'FIN'
