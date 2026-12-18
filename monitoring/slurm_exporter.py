#!/usr/bin/env python3
"""Exportateur Prometheus minimal pour Slurm (notre code, bibliothèque standard uniquement).

Lit `sinfo` et `squeue` et publie sur http://:9341/metrics :
  slurm_up                              1 si Slurm répond
  slurm_nodes{state}                    nombre de nœuds par état (idle, allocated, mixed, down...)
  slurm_node_cpus_alloc{node}           cœurs alloués par nœud
  slurm_node_cpus_total{node}           cœurs total par nœud
  slurm_jobs{state}                     travaux par état (running, pending...)
  slurm_user_jobs{user,state}           travaux par utilisateur
"""
import http.server
import subprocess

PORT = 9341


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=10, check=True).stdout


def collect():
    out = []
    try:
        nodes = {}
        for line in run(["sinfo", "-h", "-N", "-o", "%N %T %C"]).splitlines():
            name, state, cpus = line.split()
            alloc, _idle, _other, total = (int(x) for x in cpus.split("/"))
            nodes[name] = (state.rstrip("*~#$@+%!"), alloc, total)
        jobs = [l.split() for l in run(["squeue", "-h", "-o", "%u %T"]).splitlines() if l.strip()]
    except Exception:
        return "# HELP slurm_up 1 si Slurm répond\n# TYPE slurm_up gauge\nslurm_up 0\n"

    out += ["# HELP slurm_up 1 si Slurm répond", "# TYPE slurm_up gauge", "slurm_up 1"]

    out += ["# HELP slurm_nodes Nombre de nœuds par état", "# TYPE slurm_nodes gauge"]
    states = {"idle": 0, "allocated": 0, "mixed": 0, "down": 0}
    for state, _, _ in nodes.values():
        states[state] = states.get(state, 0) + 1
    out += [f'slurm_nodes{{state="{s}"}} {n}' for s, n in sorted(states.items())]

    out += ["# HELP slurm_node_cpus_alloc Cœurs alloués par nœud", "# TYPE slurm_node_cpus_alloc gauge"]
    out += [f'slurm_node_cpus_alloc{{node="{n}"}} {a}' for n, (_, a, _) in sorted(nodes.items())]
    out += ["# HELP slurm_node_cpus_total Cœurs par nœud", "# TYPE slurm_node_cpus_total gauge"]
    out += [f'slurm_node_cpus_total{{node="{n}"}} {t}' for n, (_, _, t) in sorted(nodes.items())]

    out += ["# HELP slurm_jobs Travaux par état", "# TYPE slurm_jobs gauge"]
    by_state = {"running": 0, "pending": 0}
    by_user = {}
    for user, state in jobs:
        s = state.lower()
        by_state[s] = by_state.get(s, 0) + 1
        by_user[(user, s)] = by_user.get((user, s), 0) + 1
    out += [f'slurm_jobs{{state="{s}"}} {n}' for s, n in sorted(by_state.items())]

    out += ["# HELP slurm_user_jobs Travaux par utilisateur et état", "# TYPE slurm_user_jobs gauge"]
    out += [f'slurm_user_jobs{{user="{u}",state="{s}"}} {n}' for (u, s), n in sorted(by_user.items())]
    return "\n".join(out) + "\n"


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
    print(f"[slurm-exporter] http://0.0.0.0:{PORT}/metrics", flush=True)
    http.server.ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
