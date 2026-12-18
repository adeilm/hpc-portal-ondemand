#!/bin/bash
# Démarrage du portail : Munge (pour parler à Slurm), sshd (terminal web), puis Apache.
set -euo pipefail
log() { echo "[ondemand] $*"; }

# 0. Après un arrêt/redémarrage : effacer les traces des anciens serveurs
#    (sockets NGINX par utilisateur, fichiers pid), sinon le portail répond 503.
rm -rf /var/run/ondemand-nginx/* /run/munge/*.pid /run/httpd/*.pid 2>/dev/null || true

# 1. Munge : même clé que le cluster
for _ in $(seq 120); do [ -s /shared/munge.key ] && break; sleep 1; done
install -o munge -g munge -m 0400 /shared/munge.key /etc/munge/munge.key
mkdir -p /run/munge && chown munge:munge /run/munge
runuser -u munge -- /usr/sbin/munged

# 2. sshd : le terminal web se connecte ici (nœud de connexion)
ssh-keygen -A >/dev/null
/usr/sbin/sshd

# 3. Certificat HTTPS auto-signé (en production : certificat de l'établissement)
if [ ! -s /etc/pki/tls/certs/ood.crt ]; then
  openssl req -x509 -nodes -newkey rsa:2048 -days 365 \
    -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" \
    -keyout /etc/pki/tls/private/ood.key -out /etc/pki/tls/certs/ood.crt 2>/dev/null
  log "certificat créé"
fi

# 4. Secret du client Keycloak injecté depuis .env (jamais écrit dans Git)
sed -e "s|__OIDC_CLIENT_SECRET__|${OIDC_CLIENT_SECRET}|" \
    -e "s|__OIDC_CRYPTO_PASSPHRASE__|${OIDC_CRYPTO_PASSPHRASE}|" /config/ood_portal.yml > /etc/ood/config/ood_portal.yml
chmod 600 /etc/ood/config/ood_portal.yml

# 4b. Réglages du tableau de bord (titre, français, menus) : OnDemand ne lit
#     que des fichiers appartenant à root, on les copie donc avec ce propriétaire.
mkdir -p /etc/ood/config/ondemand.d
install -o root -g root -m 0644 /config/ondemand.d/*.yml /etc/ood/config/ondemand.d/

# 5. Génère la configuration Apache à partir de ood_portal.yml
/opt/ood/ood-portal-generator/sbin/update_ood_portal -f

log "portail prêt sur https://localhost"
exec /usr/sbin/httpd -DFOREGROUND
