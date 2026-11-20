#!/usr/bin/env bash
# Envoie un message de test au webhook Discord defini dans .env (URL jamais affichee).
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ENV_FILE="${ENV_FILE:-$ROOT/.env}"
MESSAGE="${1:-Test alerte Groupe 5 - canal Discord operationnel}"

if [ ! -f "$ENV_FILE" ]; then
  printf 'Fichier .env absent.\n' >&2
  exit 1
fi
WEBHOOK="$(sed -n 's/^DISCORD_WEBHOOK_URL=//p' "$ENV_FILE" | head -n 1)"
if [ -z "$WEBHOOK" ]; then
  printf 'DISCORD_WEBHOOK_URL vide dans .env : creer le salon Discord et renseigner l URL.\n' >&2
  exit 1
fi
if ! command -v curl >/dev/null 2>&1; then printf 'curl est requis.\n' >&2; exit 1; fi

PAYLOAD="$(printf '{"content":"%s"}' "$MESSAGE")"
CODE="$(curl -sS -o /dev/null -w '%{http_code}' --connect-timeout 5 --max-time 10 \
  -H 'Content-Type: application/json' --data "$PAYLOAD" "$WEBHOOK" 2>/dev/null || true)"
case "$CODE" in
  200|204) printf '  [OK]   Message de test envoye (HTTP %s). Verifier le salon Discord.\n' "$CODE" ;;
  *)       printf '  [KO]   Envoi impossible (HTTP %s). Verifier DISCORD_WEBHOOK_URL dans .env.\n' "${CODE:-000}" >&2; exit 1 ;;
esac
