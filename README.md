# Packet Tracer · Jean-Luc mod

Mod **no oficial** para Cisco Packet Tracer 9.0.1 (Windows): zoom y scroll suaves a la tasa de tu pantalla, tooltips y tablas con aspecto moderno, iconos nuevos en las barras y un **panel de escenarios de red** dentro del propio programa. No parchea `PacketTracer.exe` y no incluye archivos de Cisco. Lee primero [NOTICE.md](NOTICE.md).

> **EN —** Unofficial mod for Cisco Packet Tracer 9.0.1 on Windows. A Qt plugin loaded through `QT_QPA_GENERIC_PLUGINS` runs inside the Packet Tracer process and adds animated zoom (the workspace is a `QGraphicsView`), smooth vertical/horizontal scrolling, sharper palette icons, hover glow, compact PDU table, and a native "Escenarios de red" panel that switches the live network between static / RIPv2 and SSH / Telnet. It does not patch the executable and ships no Cisco files. Not affiliated with Cisco. Spanish documentation below.

## Qué hace

| Mejora | Cómo |
|---|---|
| **Zoom suave** | Ctrl+rueda animado (~144 Hz). El plugin deja que PT aplique su paso, devuelve la vista al estado anterior y anima hasta el nuevo; el estado final es el que calculó PT. |
| **Scroll suave** | Vertical, horizontal, Shift+rueda y touchpad. Sobre la lista de modelos de dispositivos la rueda es horizontal y frena en los extremos. |
| **Paleta nítida** | PT reducía cada PNG de 128 px a 45 px lógicos y Qt lo estiraba a 56 px (dos remuestreos). El plugin rehace cada icono a su resolución física: nitidez medida +26 %. |
| **Brillo al pasar el cursor** | Animación en los botones de la paleta (`CDeviceButton`). |
| **Tooltips modernos** | Tarjeta redondeada con fundido; el tooltip original se saca de pantalla antes de verse. |
| **Tabla de PDU** | Cabecera marcada, divisiones de fila compactas (~21 px). |
| **Iconos** | Set de línea para la barra de herramientas y los botones de Simulación (SVG), generado por script. |
| **Panel «Escenarios de red»** | Menú *Window → Asistente de escenarios…*. Elige enrutamiento (RIPv2 / Estático / Estático + RIP) y acceso (SSH / Telnet / Telnet + SSH); lo lee de la red real y lo aplica a los equipos, deja una nota en la pizarra y puede guardar cada combinación como `.pkt`. |
| **Calentar red (DNS)** | Botón del asistente (`/api/calentar`). Avanza el reloj de PT y hace que cada PC aprenda su gateway, el servidor DNS y la salida a Internet, y deja resuelto el nombre del servidor. Medido: 6 PC listos en ~50 s; después la primera consulta DNS/HTTP responde al instante. Adapta `PCS`, `DNS_IP` y `DNS_NOMBRE` en `escenarios/app.py`. |
| **Escala** | `LanzarPT.ps1` ajusta la escala real (`QT_SCREEN_SCALE_FACTORS`): con 1.125 la pizarra gana ~18 % de alto. |

## Cómo funciona

```
LanzarPT.ps1 ──► PacketTracer.exe  (QT_QPA_GENERIC_PLUGINS=ptstyle, QT_PLUGIN_PATH=plugin\salida)
                    └─ plugin\salida\generic\ptstyle.dll   zoom, scroll, brillo, nitidez, tablas, menú, panel
tooltips\TooltipsPT.exe       reemplaza los tooltips de Qt
escenarios\app.py             servidor local 127.0.0.1 (usa el puente de archivos de packet-tracer-mcp)
```

## Requisitos
- Windows 10/11, Cisco Packet Tracer **9.0.1** instalado en `C:\Program Files\Cisco Packet Tracer 9.0.1`.
- Para compilar el plugin: Visual Studio 2022 Build Tools (C++) y Qt 6.8.3 (qtbase). Los scripts los descargan (~6,5 GB).
- Para el asistente de escenarios: [uv](https://docs.astral.sh/uv/), el módulo [packet-tracer-mcp](https://github.com/Mats2208/MCP-Packet-Tracer) y su extensión activada en Packet Tracer.

## Instalación

```powershell
.\compilar_ayudantes.ps1            # tooltips y utilidades (csc.exe de Windows)
.\plugin\instalar_toolchain.ps1     # Build Tools de VS 2022 (pide administrador)
.\plugin\obtener_qt.ps1             # Qt 6.8.3
.\plugin\build.ps1                  # compila plugin\salida\generic\ptstyle.dll
.\lanzador\LanzarPT.ps1             # abre PT con todo (-Reiniciar si ya está abierto)
```

Iconos (opcional, necesita administrador para instalar):
```powershell
.\iconos\respaldar_art.ps1                       # copia de seguridad de tu carpeta art
powershell -STA -File .\iconos\generar_iconos.ps1
.\iconos\instalar_iconos.ps1                     # y  -Accion restaurar  para volver a los originales
```

## Uso y opciones
- `LanzarPT.ps1 [-Escala 0.9] [-SinPlugin] [-SinTooltips] [-Reiniciar] [-Proyecto ruta.pkt]` — `-SinPlugin` es el modo seguro.
- Variables de entorno del plugin: `PTSTYLE_NOZOOM`, `PTSTYLE_NOSCROLL`, `PTSTYLE_NOHOVER`, `PTSTYLE_NOSHARP` (=1 para desactivar cada pieza), `PTSTYLE_GEOM`/`PTSTYLE_DUMP` (diagnóstico), `PT_BASE_PKT` (ruta del `.pkt` base del asistente).
- El asistente trae como ejemplo una red de 3 sedes: adapta `ROUTERS`, `SWITCHES`, `ESTATICAS`, `RIP`, `PINGS` y `PDUS` al inicio de `escenarios/app.py`.
- Desinstalar: borra la carpeta, ejecuta `instalar_iconos.ps1 -Accion restaurar` si cambiaste iconos y abre PT con `-SinPlugin`.

## Límites medidos
Resumen en [docs/MEDICIONES.md](docs/MEDICIONES.md): una hoja de estilos QSS global hace desaparecer los iconos de las barras (el plugin estiliza solo tablas y listas); el modo oscuro y el estilo Fusion de Qt los ignora PT; el IOS de PT solo acepta una palabra en `transport input`; los tooltips simulados no se disparan sin cursor real.

## Licencia
[MIT](LICENSE) para el código de este repositorio. Componentes de terceros y avisos: [NOTICE.md](NOTICE.md).