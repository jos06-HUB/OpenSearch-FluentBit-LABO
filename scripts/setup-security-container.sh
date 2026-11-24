#!/usr/bin/env bash
set -euo pipefail

TOOLS="/usr/share/opensearch/plugins/opensearch-security/tools"
CERTS="/usr/share/opensearch/config/certs"
SOURCE_DIR="/securityconfig"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

for name in OPENSEARCH_INITIAL_ADMIN_PASSWORD KIBANASERVER_PASSWORD FLUENTBIT_OS_PASSWORD ANALYST_SOC_PASSWORD ALERTING_ADMIN_PASSWORD; do
  if [ -z "${!name:-}" ]; then
    printf 'Variable %s absente du conteneur security-setup.\n' "$name" >&2
    exit 1
  fi
done

for file in root-ca.crt admin.crt admin.key; do
  if [ ! -r "$CERTS/$file" ]; then
    printf 'Certificat illisible : %s (lancer scripts/gen-certs.sh).\n' "$CERTS/$file" >&2
    exit 1
  fi
done

hash_password() {
  "$TOOLS/hash.sh" -p "$1" | tr -d '\n'
}

ADMIN_HASH="$(hash_password "$OPENSEARCH_INITIAL_ADMIN_PASSWORD")"
KIBANASERVER_HASH="$(hash_password "$KIBANASERVER_PASSWORD")"
FLUENTBIT_HASH="$(hash_password "$FLUENTBIT_OS_PASSWORD")"
ANALYST_HASH="$(hash_password "$ANALYST_SOC_PASSWORD")"
ALERTING_HASH="$(hash_password "$ALERTING_ADMIN_PASSWORD")"

users="$(<"$SOURCE_DIR/internal_users.yml")"
users="${users//@ADMIN_HASH@/$ADMIN_HASH}"
users="${users//@KIBANASERVER_HASH@/$KIBANASERVER_HASH}"
users="${users//@FLUENTBIT_HASH@/$FLUENTBIT_HASH}"
users="${users//@ANALYST_HASH@/$ANALYST_HASH}"
users="${users//@ALERTING_HASH@/$ALERTING_HASH}"
printf '%s\n' "$users" > "$WORK_DIR/internal_users.yml"
cp "$SOURCE_DIR/roles.yml" "$SOURCE_DIR/roles_mapping.yml" "$WORK_DIR/"

COMMON=(-icl -nhnv -h opensearch -p 9200 \
  -cacert "$CERTS/root-ca.crt" \
  -cert "$CERTS/admin.crt" \
  -key "$CERTS/admin.key")

for spec in "internal_users.yml:internalusers" "roles.yml:roles" "roles_mapping.yml:rolesmapping"; do
  file="${spec%%:*}"
  type="${spec##*:}"
  printf 'Chargement de %s (%s)...\n' "$file" "$type"
  "$TOOLS/securityadmin.sh" -f "$WORK_DIR/$file" -t "$type" "${COMMON[@]}"
done

printf 'Configuration de sécurité appliquée avec succès.\n'
