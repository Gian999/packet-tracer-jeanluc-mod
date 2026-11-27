# Avisos legales y de terceros

## No afiliado a Cisco
Este proyecto es un mod **no oficial** hecho por un estudiante. **No está afiliado, patrocinado ni respaldado por Cisco.**
«Cisco» y «Packet Tracer» son marcas de Cisco Systems, Inc.

- **No incluye ningún archivo de Cisco**: ni el ejecutable, ni imágenes, ni iconos originales. Hace falta tu propia instalación legítima de Packet Tracer 9.0.1.
- **No modifica `PacketTracer.exe`** ni parchea binarios. Funciona con un plugin de Qt que Qt carga por variable de entorno, y con programas auxiliares externos.
- La herramienta de iconos reemplaza archivos de imagen de la carpeta `art` de **tu** instalación (con copia de seguridad previa y comando para restaurar). Revisa el acuerdo de licencia de Cisco para tu caso antes de usarla. Todo se hace bajo tu responsabilidad.
- Los resultados medidos (versión 9.0.1.0858) pueden cambiar en otras versiones.

## Componentes de terceros
| Componente | Uso | Licencia |
|---|---|---|
| [Tabler Icons](https://github.com/tabler/tabler-icons) | Glifos de origen para `iconos/ii/generar_ii.ps1` (se descargan al ejecutarlo; copia de la licencia en `iconos/ii/LICENSE-tabler.txt`) | MIT |
| [Qt 6](https://www.qt.io/) (6.8.3, solo qtbase) | El plugin `ptstyle` se enlaza dinámicamente con Qt para compilar; se descarga con `aqtinstall`, no se incluye | LGPLv3 / comercial |
| Visual Studio 2022 Build Tools | Compilador del plugin; se descarga del instalador oficial de Microsoft, no se incluye | Licencia de Microsoft |
| [packet-tracer-mcp](https://github.com/Mats2208/MCP-Packet-Tracer) | El asistente de escenarios reutiliza su módulo de consola y puente de archivos; **no se incluye**, debe estar instalado | Consulta su repositorio |

El plugin usa Qt dinámicamente: puedes sustituir las DLL de Qt por otra versión compatible, y el código fuente completo del plugin está en `plugin/src`.