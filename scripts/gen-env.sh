#!/bin/bash
# Crée le fichier .env avec des mots de passe aléatoires (une seule fois).
# Les mots de passe restent sur cette machine : .env n'est jamais envoyé sur GitHub.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -e .env ]; then
  echo ".env existe déjà : rien à faire."
  exit 0
fi
gen() { openssl rand -base64 24 | tr -d '/+=' | cut -c1-22; }
umask 077
{
  echo "# Généré par scripts/gen-env.sh le $(date +%F)"
  for v in SLURM_DB_PASSWORD ALICE_PASSWORD BOB_PASSWORD LDAP_ADMIN_PASSWORD \
           KEYCLOAK_ADMIN_PASSWORD OIDC_CLIENT_SECRET OIDC_CRYPTO_PASSPHRASE GRAFANA_ADMIN_PASSWORD; do
    echo "$v=$(gen)"
  done
} > .env
echo ".env créé. Mot de passe de alice : voir la ligne ALICE_PASSWORD dans .env"
