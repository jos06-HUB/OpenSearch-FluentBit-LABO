#!/usr/bin/env bash
# Trafic normal continu vers la cible du groupe 5 : pages, recherches produits et logins.
# Usage : ./scripts/traffic.sh [--url http://localhost:8080] [--duration 60] [--rate 2]
# Arrêt : Ctrl+C (résumé affiché à la fin).
set -uo pipefail

BASE_URL="${BASE_URL:-}"
DURATION=0
RATE=2
COUNT=0
QUIET=0
GEOIP=1
TRAFFIC_USER="${TRAFFIC_USER:-alice}"
TRAFFIC_PASSWORD="${TRAFFIC_PASSWORD:-${APP_DEMO_PASSWORD:-}}"
TOTAL=0
N2XX=0
N3XX=0
N4XX=0
N5XX=0
NERR=0
STOP=0
START_TS=0

usage() {
  cat <<'EOF'
 trafic normal — génère du trafic HTTP réaliste vers la stack du groupe 5

Options :
  -u, --url URL       URL de base de la cible (défaut : $BASE_URL ou NGINX_PORT du .env ou http://localhost:8080)
  -d, --duration SEC  Durée totale en secondes ; 0 = infini (défaut : 0)
  -r, --rate N        Requêtes par seconde (défaut : 2)
  -n, --count N       Nombre maximum de requêtes (0 = illimité, défaut : 0)
      --no-geoip      N'ajoute pas d'en-tête X-Forwarded-For
  -q, --quiet         N'affiche que le résumé final
  -h, --help          Affiche cette aide

Identifiants par défaut : alice + APP_DEMO_PASSWORD du .env (surcharge possible
avec TRAFFIC_USER et TRAFFIC_PASSWORD). Jamais de secret de production.
EOF
}

log()  { [ "$QUIET" -eq 1 ] || printf '%s\n' "$*"; }
ok()   { printf '  \033[32m[OK]\033[0m   %s\n' "$1"; }
warn() { printf '  \033[33m[WARN]\033[0m %s\n' "$1"; }

while [ "$#" -gt 0 ]; do
  case "$1" in
    -u|--url)      BASE_URL="${2:-}"; shift 2 ;;
    -d|--duration) DURATION="${2:-}"; shift 2 ;;
    -r|--rate)     RATE="${2:-}"; shift 2 ;;
    -n|--count)    COUNT="${2:-}"; shift 2 ;;
    --no-geoip)    GEOIP=0; shift ;;
    -q|--quiet)    QUIET=1; shift ;;
    -h|--help)     usage; exit 0 ;;
    *) printf 'Option inconnue : %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

if ! command -v curl >/dev/null 2>&1; then
  printf 'curl est requis.\n' >&2
  exit 1
fi

SLEEP_BETWEEN="$(awk -v r="$RATE" 'BEGIN { printf "%.3f", 1/r }')"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -z "$BASE_URL" ]; then
  if [ -f "$ROOT/.env" ]; then
    PORT="$(sed -n 's/^NGINX_PORT=//p' "$ROOT/.env" | head -n 1)"
    BASE_URL="http://localhost:${PORT:-8080}"
  else
    BASE_URL="http://localhost:8080"
  fi
fi
BASE_URL="${BASE_URL%/}"

if [ -z "$TRAFFIC_PASSWORD" ] && [ -f "$ROOT/.env" ]; then
  TRAFFIC_PASSWORD="$(sed -n 's/^APP_DEMO_PASSWORD=//p' "$ROOT/.env" | head -n 1)"
fi

case "$DURATION" in ''|*[!0-9]*) printf -- '--duration doit être un entier.\n' >&2; exit 2 ;; esac
case "$RATE" in     ''|*[!0-9]*) printf -- '--rate doit être un entier.\n' >&2; exit 2 ;; esac
case "$COUNT" in    ''|*[!0-9]*) printf -- '--count doit être un entier.\n' >&2; exit 2 ;; esac
[ "$RATE" -gt 0 ] || { printf -- '--rate doit être > 0.\n' >&2; exit 2; }

UAS=(
  'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36'
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15'
  'Mozilla/5.0 (X11; Ubuntu; Linux x86_64; rv:133.0) Gecko/20100101 Firefox/133.0'
)
IPS=(
  '8.8.8.8' '81.2.69.142' '194.25.2.129' '41.85.160.10'
  '103.21.244.15' '177.103.15.42' '41.72.148.10' '212.102.47.19'
)
SEARCH_TERMS=(test laptop clavier écran casque souris serveur monitoring 'sql' 'livre' 'caméra' 'usb')

# Routes réellement disponibles : l'API de Kenneth peut ne pas encore être branchée.
ROUTE_HOME=0
ROUTE_PRODUCTS=0
ROUTE_LOGIN=0
probe() {
  local code
  code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 3 "$BASE_URL/health" 2>/dev/null || true)"
  if [ "$code" = 000 ] || [ -z "$code" ]; then
    warn "Cible injoignable : $BASE_URL (docker compose up -d ?)"
    return 1
  fi
  ok "Cible joignable : $BASE_URL (/health -> $code)"

  for path in / '/products?search=test'; do
    code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 3 "$BASE_URL$path" 2>/dev/null || true)"
    case "$path" in
      /)              [ "$code" != 404 ] && ROUTE_HOME=1 ;;
      /products*)     [ "$code" != 404 ] && ROUTE_PRODUCTS=1 ;;
    esac
  done

  code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 3 "$BASE_URL/login" 2>/dev/null || true)"
  [ "$code" != 404 ] && [ "$code" != 000 ] && ROUTE_LOGIN=1
  [ -z "$TRAFFIC_PASSWORD" ] && warn 'APP_DEMO_PASSWORD introuvable : pas de connexions dans le trafic normal'

  if [ "$ROUTE_HOME" -eq 1 ]; then ok 'Route / disponible'; else warn 'Route / indisponible (404)'; fi
  if [ "$ROUTE_PRODUCTS" -eq 1 ]; then ok 'Route /products disponible'; else warn 'Route /products?search= indisponible (Kenneth ?)'; fi
  if [ "$ROUTE_LOGIN" -eq 1 ]; then ok 'Route /login disponible'; else warn 'Route /login indisponible (Kenneth ?)'; fi
  return 0
}

trap 'STOP=1' INT TERM

summary() {
  local elapsed=$(( $(date +%s) - START_TS ))
  printf '\n== Résumé du trafic normal ==\n'
  printf '  Durée      : %s s\n' "$elapsed"
  printf '  Requêtes   : %d (2xx=%d 3xx=%d 4xx=%d 5xx=%d erreurs=%d)\n' \
    "$TOTAL" "$N2XX" "$N3XX" "$N4XX" "$N5XX" "$NERR"
  [ "$elapsed" -gt 0 ] && printf '  Débit moyen: %d req/s\n' "$(( TOTAL / elapsed ))"
  return 0
}

log "== Trafic normal Groupe 5 -> $BASE_URL (rate=${RATE}/s, duration=${DURATION:-infini})"
probe || { summary; exit 1; }
START_TS=$(date +%s)

while [ "$STOP" -eq 0 ]; do
  [ "$COUNT" -gt 0 ] && [ "$TOTAL" -ge "$COUNT" ] && break
  [ "$DURATION" -gt 0 ] && [ "$(( $(date +%s) - START_TS ))" -ge "$DURATION" ] && break

  pick=$(( RANDOM % 100 ))
  url="$BASE_URL/health"
  method=GET
  data=()

  if [ "$pick" -lt 45 ] && [ "$ROUTE_PRODUCTS" -eq 1 ]; then
    url="$BASE_URL/products?search=${SEARCH_TERMS[$(( RANDOM % ${#SEARCH_TERMS[@]} ))]}"
  elif [ "$pick" -lt 70 ] && [ "$ROUTE_HOME" -eq 1 ]; then
    url="$BASE_URL/"
  elif [ "$pick" -lt 80 ] && [ "$ROUTE_LOGIN" -eq 1 ] && [ -n "$TRAFFIC_PASSWORD" ]; then
    url="$BASE_URL/login"
    method=POST
    data=(-H 'Content-Type: application/json' --data "{\"username\":\"$TRAFFIC_USER\",\"password\":\"$TRAFFIC_PASSWORD\"}")
  elif [ "$pick" -lt 90 ]; then
    url="$BASE_URL/health"
  elif [ "$ROUTE_HOME" -eq 1 ]; then
    url="$BASE_URL/index.html"
  fi

  headers=(-A "${UAS[$(( RANDOM % ${#UAS[@]} ))]}")
  [ "$GEOIP" -eq 1 ] && headers+=(-H "X-Forwarded-For: ${IPS[$(( RANDOM % ${#IPS[@]} ))]}")

  code="$(curl -sS -o /dev/null -w '%{http_code}' --connect-timeout 2 --max-time 5 \
    "${headers[@]}" -X "$method" "${data[@]}" "$url" 2>/dev/null || true)"
  [ -z "$code" ] && code=000

  TOTAL=$(( TOTAL + 1 ))
  case "$code" in
    2??) N2XX=$(( N2XX + 1 )) ;;
    3??) N3XX=$(( N3XX + 1 )) ;;
    4??) N4XX=$(( N4XX + 1 )) ;;
    5??) N5XX=$(( N5XX + 1 )) ;;
    *)   NERR=$(( NERR + 1 )) ;;
  esac
  log "  [$TOTAL] $method $url -> $code"

  sleep "$SLEEP_BETWEEN"
done

summary
exit 0
