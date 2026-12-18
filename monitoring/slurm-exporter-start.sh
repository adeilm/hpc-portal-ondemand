#!/bin/bash
# Démarre Munge (pour interroger Slurm) puis l'exportateur, sans droits root.
set -euo pipefail
for _ in $(seq 120); do [ -s /shared/munge.key ] && break; sleep 1; done
install -o munge -g munge -m 0400 /shared/munge.key /etc/munge/munge.key
mkdir -p /run/munge && chown munge:munge /run/munge
runuser -u munge -- /usr/sbin/munged
exec runuser -u nobody -- python3 /opt/slurm_exporter.py
