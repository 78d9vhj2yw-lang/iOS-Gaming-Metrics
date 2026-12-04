#!/usr/bin/env python3
"""
RM Monitor · companion (Mac/Linux/Windows)

Lee el canal gráfico de Developer Services (DVT, el mismo que usa Instruments) con
pymobiledevice3 y sirve las últimas lecturas por HTTP para que la app del iPhone las muestre:

  GET /metrics -> {"gpu_device": %, "gpu_renderer": %, "gpu_tiler": %,
                   "display_fps": N, "age_s": segundos desde la última muestra, "source": "..."}

Datos REALES de la pantalla/GPU del dispositivo (no estimaciones). NO incluye GHz de CPU:
ningún canal DVT documentado lo entrega.

Requisitos
  pip install -U pymobiledevice3          # >= 11.22 recomendado
  iPhone con Modo Desarrollador activado y conectado por USB (confía en el ordenador).
  iOS 17+ : en OTRA terminal, `sudo pymobiledevice3 remote tunneld` y usa --tunnel
  iOS 16-: monta la Developer Disk Image: `pymobiledevice3 mounter auto-mount`

Uso
  python3 rm_companion.py --tunnel        # iOS 17+
  python3 rm_companion.py                 # iOS 16 o inferior
  python3 rm_companion.py --selftest      # prueba el parser sin dispositivo
"""
import argparse, json, re, socket, subprocess, sys, threading, time, hmac
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

KEYS = {
    "Device Utilization %": "gpu_device",
    "Renderer Utilization %": "gpu_renderer",
    "Tiler Utilization %": "gpu_tiler",
    "CoreAnimationFramesPerSecond": "display_fps",
}
state = {v: None for v in KEYS.values()}
state.update(last=0.0, source="pymobiledevice3 · DVT graphics")
AUTH_TOKEN = ""
lock = threading.Lock()


def walk(obj, out):
    """Busca las claves de interés en cualquier nivel de un JSON."""
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k in KEYS and isinstance(v, (int, float)) and not isinstance(v, bool):
                value = float(v)
                name = KEYS[k]
                limit = 240.0 if name == "display_fps" else 100.0
                if 0.0 <= value <= limit:
                    out[name] = value
            else:
                walk(v, out)
    elif isinstance(obj, list):
        for v in obj:
            walk(v, out)


def parse_line(line):
    """Acepta JSON (una línea) o texto tipo repr de Python/clave: valor."""
    out = {}
    line = line.strip()
    if not line:
        return out
    try:
        walk(json.loads(line), out)
    except ValueError:
        pass
    if not out:
        for key, name in KEYS.items():
            m = re.search(r"""['"]?%s['"]?\s*[:=]\s*([0-9]+(?:\.[0-9]+)?)""" % re.escape(key), line)
            if m:
                value = float(m.group(1))
                limit = 240.0 if name == "display_fps" else 100.0
                if 0.0 <= value <= limit:
                    out[name] = value
    return out


def feed(line):
    got = parse_line(line)
    if got:
        with lock:
            state.update(got)
            state["last"] = time.time()
    return got


def reader(cmd):
    backoff = 2
    while True:
        print("[companion] ejecutando:", " ".join(cmd), flush=True)
        try:
            p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
            for line in p.stdout:
                if not feed(line):
                    print("[pmd3]", line.rstrip(), flush=True)  # muestra errores/avisos de la herramienta
            p.wait()
        except FileNotFoundError:
            sys.exit("No encuentro 'pymobiledevice3'. Instala: pip install -U pymobiledevice3")
        print(f"[companion] el comando terminó; reintento en {backoff}s", flush=True)
        time.sleep(backoff)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?", 1)[0]
        if path == "/health":
            self.send_response(200); self.send_header("Content-Type", "application/json")
            payload = json.dumps({"status": "ok"}).encode()
            self.send_header("Content-Length", str(len(payload))); self.end_headers(); self.wfile.write(payload)
            return
        if path != "/metrics":
            self.send_response(404); self.end_headers(); return
        supplied = self.headers.get("Authorization", "")
        expected = "Bearer " + AUTH_TOKEN
        if not AUTH_TOKEN or not hmac.compare_digest(supplied, expected):
            self.send_response(401); self.send_header("WWW-Authenticate", "Bearer")
            self.send_header("Content-Length", "0"); self.end_headers(); return
        with lock:
            body = dict(state)
        last = body.pop("last")
        body["age_s"] = (time.time() - last) if last else 9999
        data = json.dumps(body).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *a):
        pass


def local_ip():
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("10.255.255.255", 1))
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"


def selftest():
    cases = [
        ('{"Device Utilization %": 41, "Renderer Utilization %": 38, "Tiler Utilization %": 12, "CoreAnimationFramesPerSecond": 58}',
         {"gpu_device": 41.0, "gpu_renderer": 38.0, "gpu_tiler": 12.0, "display_fps": 58.0}),
        ("{'Device Utilization %': 7, 'CoreAnimationFramesPerSecond': 120}",
         {"gpu_device": 7.0, "display_fps": 120.0}),
        ('{"sample": {"inner": {"CoreAnimationFramesPerSecond": 60.5}}}', {"display_fps": 60.5}),
        ("texto sin datos", {}),
        ('{"Device Utilization %": 140, "CoreAnimationFramesPerSecond": 300}', {}),
        ('{"Device Utilization %": -1, "Renderer Utilization %": 50}', {"gpu_renderer": 50.0}),
        ('{"Device Utilization %": true}', {}),
    ]
    for line, expected in cases:
        got = parse_line(line)
        assert got == expected, (line, got, expected)
    print("selftest OK")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--token", default=None, help="Bearer token; generated securely if omitted")
    ap.add_argument("--tunnel", nargs="?", const="", default=None,
                    help="iOS 17+: usa tunneld (opcional: UDID)")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args()
    if args.selftest:
        return selftest()
    if not (1 <= args.port <= 65535):
        ap.error("--port debe estar entre 1 y 65535")
    global AUTH_TOKEN
    AUTH_TOKEN = args.token or secrets.token_urlsafe(32)
    if len(AUTH_TOKEN) < 24:
        ap.error("--token debe tener al menos 24 caracteres")

    cmd = ["pymobiledevice3", "developer", "dvt", "graphics"]
    if args.tunnel is not None:
        cmd += ["--tunnel", args.tunnel]
    threading.Thread(target=reader, args=(cmd,), daemon=True).start()

    print(f"[companion] en el iPhone, escribe:  {local_ip()}:{args.port}", flush=True)
    print(f"[companion] token (guárdalo privado): {AUTH_TOKEN}", flush=True)
    print("[companion] /metrics requiere Authorization: Bearer <token>; no expongas este puerto a Internet.", flush=True)
    server = ThreadingHTTPServer(("0.0.0.0", args.port), Handler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\n[companion] detenido", flush=True)
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
