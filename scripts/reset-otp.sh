#!/bin/bash
# Efface le code TOTP d'un utilisateur dans Keycloak (téléphone perdu, ou nouvelle démo).
# À la prochaine connexion, Keycloak redemande de scanner le QR code.
# Usage : ./scripts/reset-otp.sh alice
set -euo pipefail
cd "$(dirname "$0")/.."
user="${1:?usage: $0 <utilisateur>}"

docker compose exec -T -e U="$user" keycloak bash -c '
  K=/opt/keycloak/bin/kcadm.sh
  $K config credentials --server http://localhost:8080/auth --realm master \
     --user "$KC_BOOTSTRAP_ADMIN_USERNAME" --password "$KC_BOOTSTRAP_ADMIN_PASSWORD" >/dev/null
  id=$($K get users -r hpc -q username="$U" -q exact=true --fields id --format csv --noquotes)
  [ -n "$id" ] || { echo "utilisateur $U inconnu de Keycloak (jamais connecté ?)"; exit 0; }
  for c in $($K get "users/$id/credentials" -r hpc --fields id,type --format csv --noquotes | grep ",otp$" | cut -d, -f1); do
    $K delete "users/$id/credentials/$c" -r hpc
  done
  echo "code TOTP effacé pour $U"
'
