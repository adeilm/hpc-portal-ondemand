#!/usr/bin/env python3
"""Mesures d'un nœud de calcul pour Prometheus (tourne sur c1 et c2, port 9101).

Lit le cgroup du nœud (cgroup v2) :
  hpc_node_cpu_seconds_total   temps CPU consommé par le nœud (compteur)
  hpc_node_memory_bytes        mémoire utilisée par le nœud
"""
import http.server

PORT = 9101
CG = "/sys/fs/cgroup"


def collect():
    with open(f"{CG}/cpu.stat") as f:
        usage_usec = int(next(l.split()[1] for l in f if l.startswith("usage_usec")))
    with open(f"{CG}/memory.current") as f:
        mem = int(f.read())
    return (
        "# HELP hpc_node_cpu_seconds_total Temps CPU consommé par le nœud\n"
        "# TYPE hpc_node_cpu_seconds_total counter\n"
        f"hpc_node_cpu_seconds_total {usage_usec / 1e6}\n"
        "# HELP hpc_node_memory_bytes Mémoire utilisée par le nœud\n"
        "# TYPE hpc_node_memory_bytes gauge\n"
        f"hpc_node_memory_bytes {mem}\n"
    )


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/metrics":
            self.send_response(404); self.end_headers(); return
        body = collect().encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; version=0.0.4; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


if __name__ == "__main__":
    http.server.ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
