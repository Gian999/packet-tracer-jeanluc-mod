"""PT Escenarios - asistente local para combinar versiones de la red de Packet Tracer.

Combina enrutamiento (estático, RIPv2, estático con RIPv2 de respaldo) con acceso remoto (SSH, Telnet, ambos), aplica la
combinación a la red viva, la verifica leyendo los equipos, y guarda cada combinación como un .pkt en ..\\variantes.
Habla con Packet Tracer por el buzón de archivos del MCP (no necesita Claude ni el token HTTP).

Uso:  uv run --no-project --python 3.12 app.py        (abre el navegador en http://127.0.0.1:<puerto>/)
"""
from __future__ import annotations

import glob
import http.server
import json
import os
import re
import secrets
import shutil
import socketserver
import sys
import threading
import time
import webbrowser
from datetime import datetime
from pathlib import Path

# --- el paquete del MCP vive en la caché de uv ---------------------------------------------------------------
_sites = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\uv\cache\archive-v0\*\Lib\site-packages\packet_tracer_mcp")), reverse=True)
if not _sites:
    sys.exit("No se encontró el paquete packet_tracer_mcp en la caché de uv. Abre una vez el MCP (uvx packet-tracer-mcp).")
_err = None
for _s in _sites:                       # cada instalación está compilada para un Python distinto: se usa la primera que importe bien
    sys.path.insert(0, str(Path(_s).parent))
    try:
        from packet_tracer_mcp.infrastructure.execution.console_session import run_commands  # noqa: E402
        from packet_tracer_mcp.infrastructure.execution.file_bridge import FileBridge  # noqa: E402
        from packet_tracer_mcp.infrastructure.execution.live_checks import save_project_js  # noqa: E402
        from packet_tracer_mcp.infrastructure.generator.simulation_js import simulation_mode_js, send_pdu_js, FAST_FORWARD_JS  # noqa: E402
        _err = None
        break
    except Exception as e:  # noqa: BLE001
        _err = e
        sys.path.pop(0)
        for k in [k for k in sys.modules if k.startswith(("packet_tracer_mcp", "pydantic"))]:
            del sys.modules[k]
if _err:
    sys.exit(f"No se pudo importar el paquete del MCP con este Python ({sys.version.split()[0]}): {_err}\nUsa: uv run --no-project --python 3.15 app.py")
RAIZ = Path(__file__).resolve().parent
BASE_PKT = Path(os.environ.get("PT_BASE_PKT", str(RAIZ.parent / "red_base.pkt")))   # .pkt entregable (RIPv2 + SSH); cámbialo con la variable PT_BASE_PKT
VARIANTES = RAIZ.parent / "variantes"
RESPALDOS = RAIZ.parent / "respaldos"
PROYECTO = BASE_PKT.parent
VARIANTES.mkdir(exist_ok=True)
RESPALDOS.mkdir(exist_ok=True)

fb = FileBridge()
TOKEN = secrets.token_urlsafe(24)

# --- datos de la red (tabla VLSM del informe) ----------------------------------------------------------------
ROUTERS = ["R-CENTRAL", "R-NORTE", "R-SUR"]
ROUTERS_ALL = ROUTERS + ["ISP"]
SWITCHES = ["SW-CENTRAL", "SW-SRV", "SW-NORTE", "SW-SUR"]
TODOS = ROUTERS_ALL + SWITCHES
ESTATICAS = {   # (red, mascara, siguiente salto)
    "R-CENTRAL": [("172.16.1.64", "255.255.255.224", "172.16.1.130"), ("172.16.1.112", "255.255.255.240", "172.16.1.134"),
                  ("172.16.1.136", "255.255.255.252", "172.16.1.130")],
    "R-NORTE": [("172.16.1.0", "255.255.255.192", "172.16.1.129"), ("172.16.1.96", "255.255.255.240", "172.16.1.129"),
                ("172.16.1.112", "255.255.255.240", "172.16.1.138"), ("172.16.1.132", "255.255.255.252", "172.16.1.129"),
                ("0.0.0.0", "0.0.0.0", "172.16.1.129")],
    "R-SUR": [("172.16.1.0", "255.255.255.192", "172.16.1.133"), ("172.16.1.96", "255.255.255.240", "172.16.1.133"),
              ("172.16.1.64", "255.255.255.224", "172.16.1.137"), ("172.16.1.128", "255.255.255.252", "172.16.1.133"),
              ("0.0.0.0", "0.0.0.0", "172.16.1.133")],
}
RIP = {
    "R-CENTRAL": ["router rip", "version 2", "no auto-summary", "network 172.16.0.0", "passive-interface GigabitEthernet0/0",
                  "passive-interface GigabitEthernet0/1", "default-information originate", "exit"],
    "R-NORTE": ["router rip", "version 2", "no auto-summary", "network 172.16.0.0", "passive-interface GigabitEthernet0/0", "exit"],
    "R-SUR": ["router rip", "version 2", "no auto-summary", "network 172.16.0.0", "passive-interface GigabitEthernet0/0", "exit"],
}
PINGS = [("PC-CENTRAL-1", "172.16.1.67", "Central → Norte"), ("PC-CENTRAL-1", "172.16.1.115", "Central → Sur"),
         ("PC-NORTE-1", "172.16.1.99", "Norte → Servidor interno"), ("PC-SUR-1", "172.16.1.3", "Sur → Central"),
         ("PC-CENTRAL-1", "8.8.8.8", "Central → Internet (8.8.8.8)")]
# el IOS de PT solo acepta UNA palabra en "transport input" (all | none | ssh | telnet): "telnet ssh" da % Invalid input (medido)
ACCESO_TXT = {"ssh": "ssh", "telnet": "telnet", "ambos": "all"}
# paquetes que se envían al verificar: aparecen como sobres en la lista de PDU de Packet Tracer (derecha) con su estado Successful / Failed
PDUS = [("PC-CENTRAL-1", "PC-NORTE-1"), ("PC-CENTRAL-1", "PC-SUR-1"), ("PC-NORTE-1", "SRV-INTERNO"),
        ("PC-SUR-1", "PC-CENTRAL-1"), ("PC-CENTRAL-1", "SRV-INTERNET")]

# equipos que se "calientan" antes de exponer: (PC, puerta de enlace)
PCS = [("PC-CENTRAL-1", "172.16.1.1"), ("PC-CENTRAL-2", "172.16.1.1"), ("PC-NORTE-1", "172.16.1.65"),
       ("PC-NORTE-2", "172.16.1.65"), ("PC-SUR-1", "172.16.1.113"), ("PC-SUR-2", "172.16.1.113")]
DNS_IP, DNS_NOMBRE, INTERNET_IP = "172.16.1.99", "www.andes.local", "8.8.8.8"

# --- trabajos en segundo plano -------------------------------------------------------------------------------
job = {"running": False, "name": "", "log": [], "result": None}
job_lock = threading.Lock()


def log(msg: str, kind: str = "info", device: str = "") -> None:
    with job_lock:
        job["log"].append({"t": datetime.now().strftime("%H:%M:%S"), "kind": kind, "device": device, "msg": msg})


def run_job(name: str, fn, *args) -> bool:
    with job_lock:
        if job["running"]:
            return False
        job.update(running=True, name=name, log=[], result=None)

    def runner():
        try:
            res = fn(*args)
            with job_lock:
                job["result"] = res
        except Exception as e:  # noqa: BLE001
            log(f"Error inesperado: {e}", "error")
            with job_lock:
                job["result"] = {"ok": False, "error": str(e)}
        finally:
            with job_lock:
                job["running"] = False
    threading.Thread(target=runner, daemon=True).start()
    return True


# --- acceso a equipos ----------------------------------------------------------------------------------------
def cli(dev: str, cmds: list[str], timeout: float = 40.0):
    return run_commands(fb.send_and_wait, dev, cmds, timeout=timeout)


def asegurar_privilegiado(dev: str) -> None:
    r = cli(dev, [""])
    mode = (r.final_mode or "").lower()
    if mode == "logout":
        cli(dev, ["cisco", "enable", "class"])
    elif mode == "user":
        cli(dev, ["enable", "class"])
    elif mode.startswith("config"):
        cli(dev, ["end"])


def configurar(dev: str, lineas: list[str], guardar: bool = True) -> list[str]:
    """Aplica líneas de configuración y devuelve las que IOS rechazó (ignorando 'No matching route' al quitar rutas)."""
    asegurar_privilegiado(dev)
    r = cli(dev, ["configure terminal", *lineas, "end"])
    rechazadas = []
    for x in r.results:
        if x.status == "error" and "No matching route" not in x.output and "not found" not in x.output.lower():
            rechazadas.append(f"{x.command}  →  {x.output.strip().splitlines()[-1] if x.output.strip() else 'rechazado'}")
    if guardar:
        cli(dev, ["copy running-config startup-config", ""])
    if not r.ok:
        rechazadas.append(r.error)
    return rechazadas


def leer(dev: str, cmd: str) -> str:
    asegurar_privilegiado(dev)
    r = cli(dev, [cmd])
    return r.results[-1].output if r.results else ""


# --- pasos ---------------------------------------------------------------------------------------------------
def lineas_enrutamiento(dev: str, modo: str) -> list[str]:
    quitar = [f"no ip route {n} {m} {g}" for n, m, g in ESTATICAS[dev]]
    poner = [f"ip route {n} {m} {g}" for n, m, g in ESTATICAS[dev]]
    if modo == "rip":
        return quitar + RIP[dev]
    if modo == "static":
        return ["no router rip"] + poner
    if modo == "both":
        return RIP[dev] + poner
    raise ValueError(modo)


ETQ_RUTEO = {"rip": "RIPv2", "static": "Estático", "both": "Estático + RIPv2 de respaldo"}
ETQ_ACCESO = {"ssh": "SSH", "telnet": "Telnet", "ambos": "Telnet + SSH"}


def _escribir_nota(texto: str | None) -> tuple[bool, str]:
    """Borra la nota 'ESCENARIO ACTIVO' anterior (solo esa; nunca las demás notas del diagrama) y, si hay texto, escribe la nueva."""
    alta = ""
    if texto:
        alta = ("var z=(typeof lw.getIncNoteZOrder==='function')?lw.getIncNoteZOrder():0;"
                f"lw.addNote(40,16,z,{json.dumps(texto)});")
    js = (
        "try{var lw=ipc.appWindow().getActiveWorkspace().getLogicalWorkspace();"
        "var ids=lw.getCanvasNoteIds()||[];var quitadas=0;"
        "for(var i=0;i<ids.length;i++){try{var tx=String(lw.getCanvasNoteText(ids[i])||'');"
        "if(tx.indexOf('ESCENARIO ACTIVO')===0){if(lw.removeCanvasItem(ids[i]))quitadas++;}}catch(e){}}"
        + alta + "reportResult('OK:'+quitadas);}catch(e){reportResult('ERR:'+e);}"
    )
    r = fb.send_and_wait(js, 15)
    return bool(r and r.startswith("OK:")), str(r)


def nota_escenario(cfg: dict) -> bool:
    """La nota solo aparece cuando el escenario NO es la base (RIPv2 + SSH): así el .pkt entregable nunca la lleva por accidente."""
    if cfg["enrutamiento"] == "rip" and cfg["acceso"] == "ssh":
        ok, r = _escribir_nota(None)
        log("Escenario base: sin nota en la pizarra." if ok else f"No se pudo limpiar la nota: {r}", "ok" if ok else "error")
        return ok
    texto = (f"ESCENARIO ACTIVO: {ETQ_RUTEO.get(cfg['enrutamiento'], cfg['enrutamiento'])} | acceso {ETQ_ACCESO.get(cfg['acceso'], cfg['acceso'])}"
             + ("" if cfg["acceso"] == "ssh" else f" ({cfg['alcance']})") + f" | {datetime.now():%H:%M}")
    ok, r = _escribir_nota(texto)
    log(("Nota en la pizarra: " + texto + "  (se guarda dentro del .pkt si guardas; «Restaurar base» la quita)") if ok else f"No se pudo escribir la nota: {r}", "ok" if ok else "error")
    return ok

def aplicar(cfg: dict) -> dict:
    ruteo, acceso, alcance = cfg["enrutamiento"], cfg["acceso"], cfg["alcance"]
    blockfor, simulacion = bool(cfg.get("blockfor", True)), bool(cfg.get("simulacion", False))
    if not fb.pt_alive():
        log("Packet Tracer no responde (¿está abierto con la extensión MCP?).", "error")
        return {"ok": False, "error": "PT no responde"}
    # respaldo del archivo base antes de tocar nada
    if BASE_PKT.exists():
        dst = RESPALDOS / f"respaldo_{datetime.now():%Y%m%d-%H%M%S}.pkt"
        shutil.copy2(BASE_PKT, dst)
        log(f"Respaldo de la base: {dst.name}", "ok")
    fallos = 0
    log(f"Enrutamiento: {ruteo}", "step")
    for dev in ROUTERS:
        rech = configurar(dev, lineas_enrutamiento(dev, ruteo))
        log("configurado" if not rech else "rechazado: " + " | ".join(rech), "ok" if not rech else "error", dev)
        fallos += bool(rech)
    log(f"Acceso remoto: {acceso}, alcance: {alcance}", "step")
    en_alcance = {"norte": ["R-NORTE"], "routers": ROUTERS_ALL, "todos": TODOS}[alcance]
    for dev in TODOS:
        modo = ACCESO_TXT[acceso] if dev in en_alcance else "ssh"
        lineas = ["line vty 0 4", f"transport input {modo}", "login local", "line vty 5 15", f"transport input {modo}", "login local", "exit"]
        if dev in ROUTERS_ALL:
            lineas.append("login block-for 120 attempts 3 within 60" if blockfor else "no login block-for")
        rech = configurar(dev, lineas)
        log(f"VTY: transport input {modo}" + ("" if not rech else "  |  rechazado: " + " | ".join(rech)), "ok" if not rech else "error", dev)
        fallos += bool(rech)
    try:
        fb.send_and_wait("var __r=ipc.network();try{ipc.appWindow();}catch(e){};reportResult('ok');", 8)
        fb.send_and_wait("ipc.simulation().setSimulationMode(%s);reportResult('ok');" % ("true" if simulacion else "false"), 8)
        log("Modo Simulación " + ("activado" if simulacion else "desactivado"), "ok")
    except Exception as e:  # noqa: BLE001
        log(f"No se pudo cambiar el modo de simulación: {e}", "error")
    if not fallos:
        nota_escenario(cfg)
    log("Listo. Esperando a que la red converja; usa «Verificar».", "ok" if not fallos else "error")
    return {"ok": fallos == 0, "fallos": fallos}


def verificar(_cfg: dict | None = None) -> dict:
    checks = []

    def add(nombre, ok, detalle=""):
        checks.append({"nombre": nombre, "ok": bool(ok), "detalle": detalle})
        log(f"{'✔' if ok else '✘'} {nombre} {detalle}", "ok" if ok else "error")

    log("Leyendo configuración de los equipos…", "step")
    estado = {}
    for dev in ROUTERS:
        out = leer(dev, "show running-config | include ^router rip|^ip route")
        tiene_rip = "router rip" in out
        estaticas = [l for l in out.splitlines() if l.startswith("ip route") and "0.0.0.0 0.0.0.0 209.165" not in l]
        estado[dev] = {"rip": tiene_rip, "estaticas": len(estaticas)}
        add(f"{dev}: enrutamiento", True, f"RIP={'sí' if tiene_rip else 'no'}, rutas estáticas={len(estaticas)}")
    acc = {}
    for dev in TODOS:
        out = leer(dev, "show running-config | include transport input")
        modos = sorted({l.strip().replace("transport input ", "") for l in out.splitlines() if "transport input" in l})
        # con "transport input all" (valor por defecto) IOS no escribe la línea en la configuración: se interpreta como all
        # solo si la lectura funcionó (el modo no quedó en logout)
        if not modos and "% Invalid" not in out and "Password" not in out:
            modos = ["all (predeterminado)"]
        acc[dev] = modos
        add(f"{dev}: acceso VTY", bool(modos), ", ".join(modos) or "sin datos")
    for dev in ROUTERS_ALL:
        out = leer(dev, "show login")
        add(f"{dev}: bloqueo de login", "Normal-Mode" in out, "Normal-Mode" if "Normal-Mode" in out else "¡en Quiet-Mode o desactivado!")
    log("Enviando paquetes ICMP en Packet Tracer (míralos en la lista de PDU, abajo a la derecha)…", "step")
    for s, dd in PDUS:
        r = fb.send_and_wait(send_pdu_js(s, dd), 15)
        try:
            ok_pdu = bool(r and json.loads(r).get("ok"))
        except ValueError:
            ok_pdu = False
        log(f"paquete {s} → {dd}: " + ("enviado" if ok_pdu else f"no se pudo enviar ({r})"), "ok" if ok_pdu else "error")
        time.sleep(1.2)
    log("Pruebas de conectividad (se repite una vez si el primer ping se pierde por ARP)…", "step")
    for pc, ip, nombre in PINGS:
        recibidos = 0
        for _ in range(2):
            r = cli(pc, [f"ping {ip}"], timeout=45)
            m = re.search(r"Received = (\d+)", r.results[-1].output if r.results else "")
            recibidos = int(m.group(1)) if m else 0
            if recibidos >= 3:
                break
        add(f"Ping {nombre}", recibidos >= 3, f"{recibidos}/4 respuestas")
    ok = all(c["ok"] for c in checks)
    log("Verificación completa: todo correcto." if ok else "Verificación completa: hay puntos por revisar.", "ok" if ok else "error")
    return {"ok": ok, "checks": checks, "estado": estado, "acceso": acc}


def calentar_red(_cfg: dict | None = None) -> dict:
    """Acelerador de DNS/HTTP: deja la red lista para exponer.

    El primer ping de cada PC se pierde mientras aprende la MAC (ARP) de su puerta de enlace y la primera consulta DNS
    espera a que existan esas entradas. Aquí se adelanta todo: avanza el reloj de PT (convergencia), hace que cada PC
    aprenda su gateway, el servidor DNS y la salida a Internet, y deja resuelto www.andes.local en la caché del PC.
    Después de esto la primera prueba que haga el público ya responde al instante.
    """
    t0 = time.time()
    ff = fb.send_and_wait(FAST_FORWARD_JS, 8)
    log("Reloj de Packet Tracer adelantado (convergencia inmediata)." if ff and "true" in str(ff).lower() else
        "No se pudo adelantar el reloj (¿modo Simulación?). Se continúa igual.", "info")
    resultados = []
    for pc, gw in PCS:
        t1 = time.time()
        fila = {"pc": pc}
        for etiqueta, destino in (("gateway", gw), ("servidor", DNS_IP), ("internet", INTERNET_IP)):
            for _ in range(2):                                 # el primero puede perderse por ARP: se repite una vez
                r = cli(pc, [f"ping -n 1 {destino}"], timeout=30)
                out = r.results[-1].output if r.results else ""
                m = re.search(r"Received = (\d+)", out)
                if m and int(m.group(1)) >= 1:
                    break
            fila[etiqueta] = bool(m and int(m.group(1)) >= 1)
        r = cli(pc, [f"nslookup {DNS_NOMBRE}"], timeout=30)
        out = r.results[-1].output if r.results else ""
        fila["dns"] = DNS_IP in out and "Address" in out
        fila["seg"] = round(time.time() - t1, 1)
        resultados.append(fila)
        log(f"{pc}: gateway {'✔' if fila['gateway'] else '✘'}  servidor {'✔' if fila['servidor'] else '✘'}  "
            f"internet {'✔' if fila['internet'] else '✘'}  DNS {'✔' if fila['dns'] else '✘'}  ({fila['seg']} s)",
            "ok" if all(fila[k] for k in ("gateway", "servidor", "internet", "dns")) else "error", pc)
    fb.send_and_wait(FAST_FORWARD_JS, 8)
    ok = all(all(f[k] for k in ("gateway", "servidor", "internet", "dns")) for f in resultados)
    seg = round(time.time() - t0, 1)
    log(f"Red caliente en {seg} s: todo responde." if ok else f"Listo en {seg} s, pero hay pruebas que fallan (revisa arriba).", "ok" if ok else "error")
    return {"ok": ok, "segundos": seg, "pcs": resultados}


def leer_estado(_cfg: dict | None = None) -> dict:
    """Lee la configuración viva de PT y la traduce a la misma elección que muestra la interfaz (enrutamiento, acceso, alcance)."""
    log("Leyendo la arquitectura actual de Packet Tracer…", "step")
    rutas = {}
    for dev in ROUTERS:
        out = leer(dev, "show running-config | include ^router rip|^ip route")
        rip = "router rip" in out
        est = [l for l in out.splitlines() if l.startswith("ip route") and "0.0.0.0 0.0.0.0 209.165" not in l]
        rutas[dev] = (rip, len(est))
    hay_rip = any(r for r, _ in rutas.values())
    hay_est = any(n for _, n in rutas.values())
    enrut = "both" if hay_rip and hay_est else "static" if hay_est else "rip"
    modos = {}
    for dev in TODOS:
        out = leer(dev, "show running-config | include transport input")
        m = sorted({l.strip().replace("transport input ", "") for l in out.splitlines() if "transport input" in l})
        modos[dev] = m[0] if len(m) == 1 else ("all" if not m else "mixto")     # sin línea = all (valor por defecto)
    fuera = [dev for dev, m in modos.items() if m != "ssh"]
    if not fuera:
        acceso, alcance = "ssh", "norte"
    else:
        tipo = {modos[d] for d in fuera}
        acceso = "telnet" if tipo == {"telnet"} else "ambos"
        alcance = "norte" if fuera == ["R-NORTE"] else "routers" if set(fuera) <= set(ROUTERS_ALL) else "todos"
    log(f"Estado actual: enrutamiento={enrut}, acceso={acceso}" + ("" if acceso == "ssh" else f" ({alcance})"), "ok")
    return {"ok": True, "estado": {"enrutamiento": enrut, "acceso": acceso, "alcance": alcance}}

def guardar(nombre: str, base: bool = False) -> dict:
    nombre = re.sub(r"[^A-Za-z0-9_.-]", "_", nombre)
    if not nombre.lower().endswith(".pkt"):
        nombre += ".pkt"
    if base:
        _escribir_nota(None)                 # el entregable nunca lleva la nota de escenario
    carpeta = PROYECTO if base else VARIANTES
    r = fb.send_and_wait(save_project_js(str(carpeta).replace("\\", "/"), nombre, True), 60)
    ok = bool(r and r.startswith("OK:"))
    log(f"Guardado {nombre}" if ok else f"No se pudo guardar: {r}", "ok" if ok else "error")
    if ok:
        log("Guardado en la carpeta base del proyecto." if base else "Nota: PT queda apuntando a este archivo; para volver a la base guarda de nuevo la base o abre el .pkt base.", "info")
    return {"ok": ok, "archivo": nombre, "respuesta": r}


def restaurar() -> dict:
    log("Restaurando la base entregable: RIPv2 + SSH, bloqueo activo, modo Realtime.", "step")
    return aplicar({"enrutamiento": "rip", "acceso": "ssh", "alcance": "norte", "blockfor": True, "simulacion": False})


def variantes() -> list[dict]:
    out = []
    for p in sorted(VARIANTES.glob("*.pkt"), key=lambda x: x.stat().st_mtime, reverse=True):
        out.append({"nombre": p.name, "kb": round(p.stat().st_size / 1024), "fecha": datetime.fromtimestamp(p.stat().st_mtime).strftime("%d/%m %H:%M")})
    return out


# --- servidor ------------------------------------------------------------------------------------------------
class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):  # silencio
        pass

    def _ok_host(self) -> bool:
        host = (self.headers.get("Host") or "").split(":")[0]
        return host in ("127.0.0.1", "localhost")

    def _send(self, code: int, body: bytes, ctype: str = "application/json; charset=utf-8"):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _json(self, obj, code=200):
        self._send(code, json.dumps(obj, ensure_ascii=False).encode("utf-8"))

    def do_GET(self):
        if not self._ok_host():
            return self._send(403, b"host no permitido", "text/plain")
        if self.path.split("?")[0] == "/":
            html = (RAIZ / "web" / "index.html").read_text(encoding="utf-8").replace("__TOKEN__", TOKEN)
            return self._send(200, html.encode("utf-8"), "text/html; charset=utf-8")
        if self.headers.get("X-Token") != TOKEN:
            return self._json({"error": "token"}, 403)
        if self.path.startswith("/api/estado"):
            return self._json({"pt": fb.pt_alive(), "variantes": variantes(), "ocupado": job["running"]})
        if self.path.startswith("/api/job"):
            desde = int(re.search(r"desde=(\d+)", self.path).group(1)) if "desde=" in self.path else 0
            with job_lock:
                return self._json({"running": job["running"], "name": job["name"], "log": job["log"][desde:], "next": len(job["log"]),
                                   "result": job["result"]})
        return self._json({"error": "no existe"}, 404)

    def do_POST(self):
        if not self._ok_host() or self.headers.get("X-Token") != TOKEN:
            return self._json({"error": "no autorizado"}, 403)
        n = int(self.headers.get("Content-Length") or 0)
        try:
            body = json.loads(self.rfile.read(n) or b"{}")
        except ValueError:
            return self._json({"error": "json"}, 400)
        p = self.path
        if p == "/api/aplicar":
            if body.get("enrutamiento") not in ("rip", "static", "both") or body.get("acceso") not in ACCESO_TXT or body.get("alcance") not in ("norte", "routers", "todos"):
                return self._json({"error": "parámetros inválidos"}, 400)
            return self._json({"iniciado": run_job("aplicar", aplicar, body)})
        if p == "/api/leer":
            return self._json({"iniciado": run_job("leer", leer_estado, body)})
        if p == "/api/calentar":
            return self._json({"iniciado": run_job("calentar", calentar_red, body)})
        if p == "/api/verificar":
            return self._json({"iniciado": run_job("verificar", verificar, body)})
        if p == "/api/guardar":
            return self._json({"iniciado": run_job("guardar", guardar, str(body.get("nombre", "variante")), bool(body.get("base", False)))})
        if p == "/api/restaurar":
            return self._json({"iniciado": run_job("restaurar", restaurar)})
        return self._json({"error": "no existe"}, 404)


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def main():
    srv = Server(("127.0.0.1", 0), Handler)
    port = srv.server_address[1]
    url = f"http://127.0.0.1:{port}/"
    print(f"PT Escenarios en {url}   (Ctrl+C para cerrar)")
    try:   # el panel nativo dentro de Packet Tracer lee este archivo para conectarse
        (RAIZ / "servidor.json").write_text(json.dumps({"port": port, "token": TOKEN, "pid": os.getpid()}), encoding="utf-8")
    except OSError:
        pass
    if "--no-browser" not in sys.argv:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
