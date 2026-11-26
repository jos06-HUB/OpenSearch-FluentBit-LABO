#!/usr/bin/env bash
# =====================================================================
#  Provisioning « as code » — Groupe 5 (OpenSearch + Fluent Bit)
#
#  Remplace toutes les étapes manuelles après « docker compose up -d » :
#    1. base GeoIP DB-IP City Lite (non versionnée)
#    2. index templates (logs-nginx, logs-app, logs-system, metrics)
#    3. tableaux de bord, index patterns et recherches sauvegardées
#    4. canaux de notification (Mailpit, Discord) et moniteurs d'alerte
#
#  Lancé automatiquement par le service « setup » de docker-compose.yml,
#  après OpenSearch, security-setup et Dashboards, et AVANT Fluent Bit
#  (Fluent Bit a besoin de la base GeoIP et des templates).
#  Idempotent : on peut le relancer sans risque.
#
#  Relancer à la main :
#    docker compose run --rm setup
#  ou depuis la machine (bash, curl, jq) :
#    OS_URL=https://localhost:9200 DASH_URL=https://localhost:5601 ./scripts/setup.sh
#
#  Le code (Git) fait foi : les objets Dashboards de même identifiant sont
#  écrasés. Exporter ses modifications en NDJSON AVANT de relancer.
# =====================================================================
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="${ENV_FILE:-$ROOT/.env}"
OS_URL="${OS_URL:-https://opensearch:9200}"
DASH_URL="${DASH_URL:-https://dashboards:5601}"
CA="${CA_CERT:-$ROOT/certs/root-ca.crt}"
TEMPLATES="logs-nginx logs-app logs-system metrics"

ok()   { printf '  [OK]   %s\n' "$1"; }
ko()   { printf '  [KO]   %s\n' "$1"; }
step() { printf '\n== %s\n' "$1"; }
CRITICAL=0   # GeoIP ou template en échec : Fluent Bit ne doit pas démarrer
ERRORS=0     # tableaux de bord ou alertes en échec : la collecte peut tourner

for tool in curl jq; do
  command -v "$tool" >/dev/null 2>&1 || { printf '%s est requis.\n' "$tool" >&2; exit 1; }
done
[ -f "$ENV_FILE" ] || { printf 'Fichier .env absent (%s).\n' "$ENV_FILE" >&2; exit 1; }
[ -r "$CA" ]       || { printf 'CA illisible : %s (lancer scripts/gen-certs.sh).\n' "$CA" >&2; exit 1; }

PASS="$(sed -n 's/^OPENSEARCH_INITIAL_ADMIN_PASSWORD=//p' "$ENV_FILE" | head -n 1)"
if [ -z "$PASS" ] || printf '%s' "$PASS" | grep -q 'A_REMPLACER'; then
  printf 'OPENSEARCH_INITIAL_ADMIN_PASSWORD absent ou A_REMPLACER dans .env.\n' >&2
  exit 1
fi

# curl authentifié, TLS vérifié avec la CA maison ; le mot de passe ne s'affiche jamais
req() { curl -sS --cacert "$CA" --user "admin:$PASS" "$@"; }

wait_for() {  # wait_for NOM URL : attend une réponse 200 (3 min maximum)
  local i
  for i in $(seq 1 36); do
    [ "$(req -o /dev/null -w '%{http_code}' "$2" 2>/dev/null)" = 200 ] && { ok "$1 joignable"; return 0; }
    sleep 5
  done
  ko "$1 injoignable ($2)"; return 1
}

printf '== Provisioning Groupe 5 -> %s / %s\n' "$OS_URL" "$DASH_URL"

# --- 1. Base GeoIP ---------------------------------------------------
step "1/4 Base GeoIP DB-IP City Lite"
if bash "$ROOT/fluent-bit/christ/geoip/download-geoip.sh"; then
  ok "base GeoIP prête"
else
  ko "base GeoIP absente : Fluent Bit ne pourrait pas démarrer"
  CRITICAL=1
fi

# --- 2. Index templates ----------------------------------------------
step "2/4 Index templates"
wait_for OpenSearch "$OS_URL/_cluster/health" || exit 1
for t in $TEMPLATES; do
  code="$(req -o /dev/null -w '%{http_code}' -X PUT "$OS_URL/_index_template/$t" \
    -H 'Content-Type: application/json' --data-binary "@$ROOT/templates/$t.json")"
  if [ "$code" = 200 ]; then ok "template $t"; else ko "template $t (HTTP $code)"; CRITICAL=1; fi
done
# Un seul nœud : aucune réplique possible. Sans ce réglage, les index système du plugin
# Alerting gardent 1 réplique non assignée et le cluster reste « yellow ».
code="$(req -o /dev/null -w '%{http_code}' -X PUT "$OS_URL/_cluster/settings" \
  -H 'Content-Type: application/json' \
  --data '{"persistent":{"cluster.default_number_of_replicas":0}}')"
req -o /dev/null -X PUT "$OS_URL/.opendistro-alerting*,.opensearch-alerting*/_settings?expand_wildcards=all&allow_no_indices=true" \
  -H 'Content-Type: application/json' --data '{"index":{"number_of_replicas":0}}' 2>/dev/null
if [ "$code" = 200 ]; then ok "répliques à 0 (nœud unique, cluster vert)"; else ko "répliques à 0 (HTTP $code)"; fi

# --- 3. Tableaux de bord et recherches ---------------------------------
step "3/4 Tableaux de bord, index patterns et recherches"
if wait_for Dashboards "$DASH_URL/api/status"; then
  for f in "$ROOT"/dashboards/saved_objects/*.ndjson; do
    [ -e "$f" ] || continue
    res="$(req -X POST "$DASH_URL/api/saved_objects/_import?overwrite=true" \
      -H 'osd-xsrf: true' --form "file=@$f" 2>/dev/null)"
    if [ "$(printf '%s' "$res" | jq -r '.success' 2>/dev/null)" = true ]; then
      ok "$(basename "$f") ($(printf '%s' "$res" | jq -r '.successCount') objets)"
    else
      ko "$(basename "$f") : $(printf '%s' "$res" | jq -c '.errors // .message // .' 2>/dev/null | cut -c1-200)"
      ERRORS=1
    fi
  done
else
  ERRORS=1
fi

# --- 4. Canaux et moniteurs (script de Christ) ---------------------------
step "4/4 Canaux de notification et moniteurs"
out="$(OPENSEARCH_URL="$OS_URL" ENV_FILE="$ENV_FILE" bash "$ROOT/alerting/scripts/setup-alerts.sh" 2>&1)"
printf '%s\n' "$out" | grep -E '^\s*\[(OK|KO|--)\]'
printf '%s' "$out" | grep -q '\[KO\]' && ERRORS=1

# --- Bilan --------------------------------------------------------------
step "Bilan"
if [ "$CRITICAL" -ne 0 ]; then
  ko "échec critique (GeoIP ou templates) : Fluent Bit ne démarrera pas. Corriger puis : docker compose up -d"
  exit 1
fi
if [ "$ERRORS" -ne 0 ]; then
  ko "collecte prête, mais des tableaux de bord ou des alertes sont en échec (voir ci-dessus)"
  ko "relancer après correction : docker compose run --rm setup"
  exit 0
fi
ok "tout est provisionné : https://localhost:5601"
