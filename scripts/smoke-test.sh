#!/bin/bash
# Vérifie que la plateforme marche : Slurm, portail HTTPS, Keycloak + code,
# Jupyter sur un nœud, Prometheus + Grafana, isolation. Durée : environ 1 minute.
set -uo pipefail
cd "$(dirname "$0")/.."
ok=0; ko=0
check() {  # description commande...
  local d="$1"; shift
  if "$@" >/dev/null 2>&1; then echo "  OK  $d"; ok=$((ok+1)); else echo "  KO  $d"; ko=$((ko+1)); fi
}
dc() { docker compose exec -T "$@"; }

echo "== Slurm"
check "les 2 nœuds sont prêts (idle)"        bash -c "dc(){ docker compose exec -T \"\$@\"; }; [ \"\$(dc slurmctld sinfo -h -N -o %T | grep -c idle)\" -ge 2 ] || [ \"\$(dc slurmctld sinfo -h -N -o %T | grep -cE 'idle|mix|alloc')\" -ge 2 ]"
check "alice soumet un travail depuis le portail" dc -u alice ondemand bash -lc 'cd ~ && sbatch --wrap="hostname; sleep 5" -o smoke-%j.out'
sleep 12
check "le travail a écrit son résultat"       dc -u alice ondemand bash -lc 'grep -qE "^c[12]$" ~/smoke-*.out'
dc -u alice ondemand bash -lc 'rm -f ~/smoke-*.out'   # ne pas encombrer le dossier d'alice
check "l'historique est dans MariaDB (sacct)" dc -u alice ondemand bash -lc 'sacct -n -X -o JobID | grep -q .'

echo "== Portail"
check "HTTPS répond sur le port 443"          bash -c '[ "$(curl -sk -o /dev/null -w %{http_code} https://localhost/)" != 000 ]'
check "sans connexion : renvoyé vers Keycloak" bash -c 'curl -sk -o /dev/null -w %{redirect_url} https://localhost/pun/sys/dashboard | grep -q /auth/realms/hpc/'
check "page de connexion Keycloak (français)"  bash -c 'curl -sk -L https://localhost/pun/sys/dashboard | grep -q "Se connecter"'
check "Keycloak n'est pas exposé directement"  bash -c '! curl -s -m 3 -o /dev/null http://localhost:8080/'
check "Grafana refuse un faux nom d'utilisateur (renvoi vers Keycloak)" bash -c '[ "$(curl -sk -H "X-WEBAUTH-USER: admin" -o /dev/null -w %{http_code} https://localhost/grafana/api/user)" = 302 ]'

echo "== Parcours complet du compte de test bob : connexion + Grafana + Jupyter"
./scripts/reset-otp.sh bob >/dev/null 2>&1      # part d'un compte sans code
if out=$(timeout 300 python3 -u scripts/test-login.py bob --grafana --jupyter 2>&1); then
  echo "$out" | grep '^  OK'; ok=$((ok + $(echo "$out" | grep -c '^  OK')))
else
  echo "$out" | grep -E '^  (OK|KO)'; echo "  KO  parcours interrompu : $(echo "$out" | tail -1)"; ko=$((ko+1))
fi
dc slurmctld scancel -u bob >/dev/null 2>&1      # arrête la session Jupyter du test
./scripts/reset-otp.sh bob >/dev/null 2>&1      # efface le code du test
check "un serveur web séparé pour bob (PUN)"  bash -c "docker compose exec -T ondemand ps -eo user,comm | grep nginx | grep -q bob"

echo "== Surveillance"
check "Prometheus lit Slurm, c1 et c2"        bash -c "docker compose exec -T prometheus wget -qO- http://localhost:9090/api/v1/targets | python3 -c 'import json,sys; t=json.load(sys.stdin)[\"data\"][\"activeTargets\"]; sys.exit(0 if len(t)>=4 and all(x[\"health\"]==\"up\" for x in t) else 1)'"
check "Grafana n'est pas exposé directement"  bash -c '! curl -s -m 3 -o /dev/null http://localhost:3000/'

echo "== Isolation"
check "terminal web : alice se connecte en SSH"  docker compose exec -T -u alice ondemand ssh -o BatchMode=yes -o ConnectTimeout=5 ondemand true
check "bob ne peut pas lire /home/alice"      bash -c "! docker compose exec -T -u bob ondemand ls /home/alice"
check "le cluster n'est pas joignable de l'extérieur" bash -c '! curl -s -m 3 -o /dev/null http://localhost:6817/'

echo; echo "Résultat : $ok OK, $ko KO"
[ "$ko" -eq 0 ]
