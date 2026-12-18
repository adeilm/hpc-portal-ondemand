#!/bin/bash
# Démarrage d'un nœud de calcul (c1, c2) dans un conteneur.
# Prépare l'arbre cgroup v2 pour que Slurm limite chaque travail
# aux cœurs et à la mémoire demandés, puis lance slurmd.
set -euo pipefail
CG=/sys/fs/cgroup

# Règle cgroup v2 : pas de processus à la racine si on y active des contrôleurs.
mkdir -p "$CG/init"
while read -r pid; do echo "$pid" > "$CG/init/cgroup.procs" 2>/dev/null || true; done < "$CG/cgroup.procs"

ctrls=$(sed -e 's/^/+/' -e 's/ / +/g' < "$CG/cgroup.controllers")
echo "$ctrls" > "$CG/cgroup.subtree_control"
mkdir -p "$CG/system.slice"
echo "$ctrls" > "$CG/system.slice/cgroup.subtree_control"

# Mesures du nœud pour Prometheus (CPU, mémoire), sans droits root
runuser -u nobody -- python3 /opt/node-metrics.py &

exec /usr/local/sbin/entrypoint.sh slurmd
