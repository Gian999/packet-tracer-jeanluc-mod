# Mediciones y hallazgos (Packet Tracer 9.0.1.0858, Qt 6.8.7)

Todo se midió en una instalación real; no son suposiciones.

## Zoom y scroll
- Desde fuera del proceso, el zoom **no se puede interpolar**: cada evento de rueda con Ctrl da un paso entero de zoom sin importar su delta (4 eventos de 30 = 4 pasos). El scroll, en cambio, sí es proporcional (4 × 30 = 1 × 120) y PT es exacto con deltas ≥ 2.
- Dentro del proceso el espacio de trabajo es un `QGraphicsView` (receptor de la rueda: un `QWidget` hijo de `CLogicalWorkspace`) y cada paso cambia `transform()` de golpe (1 → 1.25, 0.9375 → 1…). Por eso el plugin sí puede animarlo.
- `QAbstractScrollArea` con `ScrollPerItem` se deja sin tocar. Una lista sin recorrido vertical pero con horizontal (modelos de dispositivos) convierte la rueda vertical en horizontal.

## Estilo
- Aplicar `qApp->setStyleSheet()` a toda la aplicación hace que Qt cambie cómo se dibujan los botones y desaparecen los iconos de las barras, incluso con una hoja casi vacía. Se estiliza **por widget** (`QTreeView`, `QTableView`).
- `QT_QPA_PLATFORM=windows:darkmode=2` y `QT_STYLE_OVERRIDE=fusion` no cambian nada: PT impone su apariencia.
- `QT_SCALE_FACTOR` no afectó en las pruebas; `QT_SCREEN_SCALE_FACTORS` sí. Con escala 1.25 la pizarra mide 483 de 801 px útiles y la tabla de PDU necesita 794 px pero tiene 615; con 1.125 la pizarra mide 572 px y la tabla cabe entera.

## Iconos
- Los botones de la paleta son `QPushButton` de la clase `CDeviceButton` con un icono ya reducido a 45×45 (o 39×39) px lógicos; con dpr 1.25 Qt lo estira a 56 px. Los nombres de objeto (`device_Routers_PT8200`) no coinciden con los de archivo (`Specific8200_40x40.png`), por eso el plugin identifica el PNG original comparando contenido.
- Servir PNG de 80 px empeoró la nitidez medida (0.668 frente a 0.787 con 128 px).
- Los SVG de la barra los recolorea PT con un único relleno: las formas deben ser rellenas (los trazos se convierten a contornos).

## Tooltips
- La ventana del tooltip tiene la clase `Qt68*QWindowToolTipDropShadowSaveBits`. `PrintWindow` devuelve un bitmap negro si la ventana está fuera de pantalla; hay que capturarla con alfa 1/255 y moverla después.
- Los tooltips no se disparan con movimientos simulados del cursor; para probarlos se llama a `QToolTip::showText` desde el plugin (`PTSTYLE_TIPTEST=1`).

## IOS y automatización
- `transport input` acepta una sola palabra (`all`, `none`, `ssh`, `telnet`); `telnet ssh` da `% Invalid input`. «Telnet + SSH» es `all`, y con `all` la línea no aparece en `running-config`.
- `winget` no funciona en Windows 10 IoT LTSC; las Build Tools se instalan con el instalador oficial.
- PT reconstruye el menú *Window* cada vez que se abre: las entradas añadidas deben reponerse en `aboutToShow`.
- Cerrar PT con cierre ordenado (no con `Stop-Process`) hace que recuerde la aceptación de la extensión MCP.