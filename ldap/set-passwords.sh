#!/bin/bash
# Pose les mots de passe de alice et bob dans l'annuaire (valeurs du fichier .env).
set -euo pipefail
BASE="dc=hpc,dc=local"
ADMIN="cn=admin,$BASE"

for _ in $(seq 60); do
  ldapsearch -x -H ldap://openldap -D "$ADMIN" -w "$LDAP_ADMIN_PASSWORD" \
    -b "uid=alice,ou=people,$BASE" -s base dn >/dev/null 2>&1 && break
  sleep 2
done

ldappasswd -x -H ldap://openldap -D "$ADMIN" -w "$LDAP_ADMIN_PASSWORD" \
  -s "$ALICE_PASSWORD" "uid=alice,ou=people,$BASE"
ldappasswd -x -H ldap://openldap -D "$ADMIN" -w "$LDAP_ADMIN_PASSWORD" \
  -s "$BOB_PASSWORD" "uid=bob,ou=people,$BASE"
echo "[ldap-init] mots de passe posés pour alice et bob"
