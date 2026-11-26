#!/usr/bin/env bash
# Charge les canaux et les 5 moniteurs dans OpenSearch via l'API (idempotent).
# Les secrets sont lus dans .env et ne sont jamais affiches ni versions.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ENV_FILE="${ENV_FILE:-$ROOT/.env}"
OS_URL="${OPENSEARCH_URL:-https://localhost:9200}"
# TLS vérifié avec la CA maison (jamais -k)
CA="${CA_CERT:-$ROOT/certs/root-ca.crt}"

if [ ! -f "$ENV_FILE" ]; then
  printf 'Fichier .env absent : cp .env.example .env puis renseigner les valeurs.\n' >&2
  exit 1
fi
for tool in curl jq; do
  if ! command -v "$tool" >/dev/null 2>&1; then printf '%s est requis.\n' "$tool" >&2; exit 1; fi
done

read_env() {
  sed -n "s/^$1=//p" "$ENV_FILE" | head -n 1
}

# Compte dédié aux alertes (moindre privilège) : moniteurs et canaux, lecture des logs, rien d'autre
USER_ALERT="alerting_admin"
PASS="$(read_env ALERTING_ADMIN_PASSWORD)"
WEBHOOK="$(read_env DISCORD_WEBHOOK_URL)"
EMAIL_TO="$(read_env ALERT_EMAIL_TO)"

if [ ! -f "$CA" ]; then
  printf 'CA absente (%s) : lancer ./scripts/gen-certs.sh.\n' "$CA" >&2
  exit 1
fi
if [ -z "$PASS" ] || printf '%s' "$PASS" | grep -q 'A_REMPLACER'; then
  printf 'ALERTING_ADMIN_PASSWORD absent ou A_REMPLACER dans .env.\n' >&2
  exit 1
fi

api() {  # api METHODE CHEMIN [corps sur stdin] -> affiche le code HTTP
  curl -sS --cacert "$CA" -o /dev/null -w '%{http_code}' --user "$USER_ALERT:$PASS" \
    -H 'Content-Type: application/json' -X "$1" --data-binary @- "$OS_URL$2" 2>/dev/null || true
}

apply_config() {
  local file="$1" id body code
  id="$(jq -r '.config_id' "$ROOT/alerting/channels/$file")"
  # Remplace les placeholders seulement dans le bon type de canal
  body="$(jq --arg url "$WEBHOOK" --arg mail "${EMAIL_TO:-soc@groupe5.local}" '
      (if .config.webhook then .config.webhook.url = $url else . end)
    | (if .config.email then .config.email.recipient_list = [{recipient: $mail}] else . end)
    ' "$ROOT/alerting/channels/$file")"
  if [ "$(printf '%s' "$body" | jq -r '.config.config_type')" = webhook ] && [ -z "$WEBHOOK" ]; then
    printf '  [--]   canal %s ignoré : DISCORD_WEBHOOK_URL vide dans .env\n' "$id"
    return 0
  fi
  # Mise à jour si le canal existe déjà, sinon création
  code="$(printf '%s' "$body" | jq '{config: .config}' | api PUT "/_plugins/_notifications/configs/$id")"
  if [ "$code" = 404 ]; then
    code="$(printf '%s' "$body" | api POST "/_plugins/_notifications/configs")"
  fi
  case "$code" in
    200|201) printf '  [OK]   canal %s (HTTP %s)\n' "$id" "$code" ;;
    *)       printf '  [KO]   canal %s (HTTP %s)\n' "$id" "${code:-000}" ;;
  esac
}

apply_monitor() {
  local file="$1" name id method path code
  name="$(jq -r '.name' "$ROOT/alerting/monitors/$file")"
  # Recherche d'un moniteur existant portant le même nom (évite les doublons)
  id="$(jq -n --arg n "$name" '{size: 1, query: {match_phrase: {"monitor.name": $n}}}' \
    | curl -sS --cacert "$CA" --user "$USER_ALERT:$PASS" -H 'Content-Type: application/json' -X POST \
      --data-binary @- "$OS_URL/_plugins/_alerting/monitors/_search" 2>/dev/null \
    | jq -r '.hits.hits[0]._id // empty' 2>/dev/null)"
  if [ -n "$id" ]; then
    method=PUT;  path="/_plugins/_alerting/monitors/$id"
  else
    method=POST; path="/_plugins/_alerting/monitors"
  fi
  code="$(api "$method" "$path" < "$ROOT/alerting/monitors/$file")"
  case "$code" in
    200|201) printf '  [OK]   moniteur %s (%s, HTTP %s)\n' "$name" "$([ "$method" = PUT ] && echo 'mis à jour' || echo 'créé')" "$code" ;;
    *)       printf '  [KO]   moniteur %s (HTTP %s)\n' "$name" "${code:-000}" ;;
  esac
}

printf '== Provisioning des alertes Groupe 5 -> %s\n' "$OS_URL"
apply_config email-account-mailpit.json
apply_config email-channel-mailpit.json
apply_config webhook-channel-discord.json
for file in INFRA-01-volume.json INFRA-02-5xx.json SEC-01-sqli.json SEC-02-bruteforce.json INFRA-03-latence.json; do
  apply_monitor "$file"
done
printf '\nVérifier dans Dashboards : Alerting -> Monitors, puis Notifications -> Channels.\n'
