#!/usr/bin/env bash
# Charge les canaux et les 4 moniteurs dans OpenSearch via l'API.
# Les secrets sont lus dans .env et ne sont jamais affiches ni versions.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ENV_FILE="${ENV_FILE:-$ROOT/.env}"
OS_URL="${OPENSEARCH_URL:-https://localhost:9200}"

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

PASS="$(read_env OPENSEARCH_INITIAL_ADMIN_PASSWORD)"
WEBHOOK="$(read_env DISCORD_WEBHOOK_URL)"
EMAIL_TO="$(read_env ALERT_EMAIL_TO)"

if [ -z "$PASS" ] || printf '%s' "$PASS" | grep -q 'A_REMPLACER'; then
  printf 'OPENSEARCH_INITIAL_ADMIN_PASSWORD absent ou A_REMPLACER dans .env.\n' >&2
  exit 1
fi

apply_config() {
  local file="$1" id="$2" body code
  body="$(jq --arg url "$WEBHOOK" --arg mail "${EMAIL_TO:-soc@groupe5.local}" \
    '.config.webhook.url = $url | .config.email.recipient_list = [$mail]' "$ROOT/alerting/channels/$file")"
  code="$(printf '%s' "$body" | curl -sS -k -o /dev/null -w '%{http_code}' \
    --user "admin:$PASS" -H 'Content-Type: application/json' -X PUT \
    --data-binary @- "$OS_URL/_plugins/_notifications/configs/$id" 2>/dev/null || true)"
  case "$code" in
    200|201) printf '  [OK]   canal %s (HTTP %s)\n' "$id" "$code" ;;
    *)       printf '  [KO]   canal %s (HTTP %s)\n' "$id" "${code:-000}" ;;
  esac
}

apply_monitor() {
  local file="$1" name id method url body code
  name="$(jq -r '.name' "$ROOT/alerting/monitors/$file")"
  id="$(curl -sS -k --user "admin:$PASS" "$OS_URL/_plugins/_alerting/monitors" 2>/dev/null \
    | jq -r --arg name "$name" '.monitors[]? | select(.name == $name) | .id' | head -n 1)"
  if [ -n "$id" ]; then
    method=PUT
    url="$OS_URL/_plugins/_alerting/monitors/$id"
  else
    method=POST
    url="$OS_URL/_plugins/_alerting/monitors"
  fi
  body="$(cat "$ROOT/alerting/monitors/$file")"
  code="$(printf '%s' "$body" | curl -sS -k -o /dev/null -w '%{http_code}' \
    --user "admin:$PASS" -H 'Content-Type: application/json' -X "$method" \
    --data-binary @- "$url" 2>/dev/null || true)"
  case "$code" in
    200|201) printf '  [OK]   moniteur %s (HTTP %s)\n' "$name" "$code" ;;
    *)       printf '  [KO]   moniteur %s (HTTP %s)\n' "$name" "${code:-000}" ;;
  esac
}

printf '== Provisioning des alertes Groupe 5 -> %s\n' "$OS_URL"
apply_config email-account-mailpit.json smtp-mailpit
apply_config email-channel-mailpit.json channel-mailpit
apply_config webhook-channel-discord.json channel-discord
for file in INFRA-01-volume.json INFRA-02-5xx.json SEC-01-sqli.json SEC-02-bruteforce.json; do
  apply_monitor "$file"
done
printf '\nVérifier dans Dashboards : Alerting -> Monitors, puis Alerting -> Destinations.\n'
