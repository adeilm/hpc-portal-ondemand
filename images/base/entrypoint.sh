#!/bin/bash
# Point d'entrée commun. Le premier argument choisit le rôle de la machine.
set -euo pipefail

role="${1:-}"
USERS="alice bob"

log() { echo "[$role] $*"; }

wait_for_file() {
  for _ in $(seq 120); do [ -s "$1" ] && return 0; sleep 1; done
  log "fichier absent : $1"; exit 1
}

wait_for_port() {  # hôte port
  for _ in $(seq 120); do
    (exec 3<>"/dev/tcp/$1/$2") 2>/dev/null && return 0
    sleep 1
  done
  log "service injoignable : $1:$2"; exit 1
}

start_munge() {
  wait_for_file /shared/munge.key
  install -o munge -g munge -m 0400 /shared/munge.key /etc/munge/munge.key
  mkdir -p /run/munge && chown munge:munge /run/munge
  runuser -u munge -- /usr/sbin/munged
}

start_sshd() {
  ssh-keygen -A >/dev/null
  /usr/sbin/sshd
}

case "$role" in

  init)
    # Exécuté une seule fois : clé Munge commune et dossiers personnels partagés.
    mkdir -p /shared
    if [ ! -s /shared/munge.key ]; then
      dd if=/dev/urandom bs=1 count=1024 of=/shared/munge.key status=none
      chmod 0400 /shared/munge.key
      log "clé Munge créée"
    fi
    for u in $USERS; do
      if [ ! -d "/home/$u/.ssh" ]; then
        mkdir -p "/home/$u/.ssh"
        cp -rT /etc/skel "/home/$u"
        ssh-keygen -q -t ed25519 -N '' -C "$u@cluster" -f "/home/$u/.ssh/id_ed25519"
        cp "/home/$u/.ssh/id_ed25519.pub" "/home/$u/.ssh/authorized_keys"
        chmod 700 "/home/$u/.ssh" && chmod 600 "/home/$u/.ssh/authorized_keys"
        chown -R "$u:research" "/home/$u"
        chmod 700 "/home/$u"          # chacun ne voit que ses fichiers
        log "dossier /home/$u créé"
      fi
    done
    ;;

  slurmdbd)
    start_munge
    # slurmdbd exige un fichier 600 appartenant à l'utilisateur slurm.
    sed "s|__DB_PASSWORD__|${SLURM_DB_PASSWORD}|" /config/slurmdbd.conf > /etc/slurm/slurmdbd.conf
    chown slurm:slurm /etc/slurm/slurmdbd.conf && chmod 600 /etc/slurm/slurmdbd.conf
    wait_for_port mariadb 3306
    /usr/sbin/slurmdbd -D &
    pid=$!
    wait_for_port localhost 6819
    # Comptabilité : cluster, compte d'équipe, utilisateurs (idempotent).
    sacctmgr -i add cluster hpc >/dev/null 2>&1 || true
    sacctmgr -i add account research Description="Equipe de recherche" >/dev/null 2>&1 || true
    for u in $USERS; do sacctmgr -i add user "$u" account=research >/dev/null 2>&1 || true; done
    log "comptabilité prête"
    wait "$pid"
    ;;

  slurmctld)
    start_munge
    wait_for_port slurmdbd 6819
    exec /usr/sbin/slurmctld -D -i
    ;;

  slurmd)
    start_munge
    start_sshd
    wait_for_port slurmctld 6817
    exec /usr/sbin/slurmd -D -N "$(hostname)"
    ;;

  *)
    exec "$@"
    ;;
esac
