#!/usr/bin/env bash
# Épreuve du feu — Groupe 5 (OpenSearch + Fluent Bit). Gille-Christ, rôle 6.
# Simule : déni de service (30 000 lignes), injection SQL, brute-force et latence INFRA-03.
# Toutes les requêtes visent UNIQUEMENT la cible locale définie par BASE_URL.
set -uo pipefail

DOS_LINES=30000   # pas « LINES » : bash la remplace par la hauteur du terminal (checkwinsize)
PARALLEL=16
SQLI_COUNT=15
BRUTE_COUNT=40
LATENCY=1
LATENCY_SECONDS=360
LATENCY_RATE=3
PAUSE=1
BASE_URL=""
QUIET=0
ROOT="$(cd "$(dirname "$0")" && pwd)"

usage() {
  cat <<'EOF'
 Épreuve du feu — injection de 30 000 lignes de logs + SQLi + brute-force + latence

Options :
  -u, --url URL         URL de la cible (défaut : $BASE_URL ou NGINX_PORT du .env ou http://localhost:8080)
  -l, --lines N         Nombre de requêtes de la phase DoS (défaut : 30000)
  -p, --parallel N      Concurrence curl (défaut : 16)
      --sqli N          Nombre de requêtes d'injection SQL (défaut : 15)
      --brute N         Nombre de tentatives de login (défaut : 40)
      --no-latency      Ignore la phase de latence INFRA-03
      --latency-seconds N  Durée de la phase latence (défaut : 360)
      --latency-rate N  Requêtes par seconde pendant la latence (défaut : 3)
      --no-pause        Enchaîne les phases sans attendre
  -q, --quiet           Réduit la verbosité
  -h, --help            Affiche cette aide

Exemples :
  ./scenario.sh --lines 30000
  ./scenario.sh --lines 3000 --no-pause --latency-seconds 30
  docker compose --profile attack run --rm attacker ./scenario.sh --lines 30000
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    -u|--url)      BASE_URL="${2:-}"; shift 2 ;;
    -l|--lines)    DOS_LINES="${2:-}"; shift 2 ;;
    -p|--parallel) PARALLEL="${2:-}"; shift 2 ;;
    --sqli)        SQLI_COUNT="${2:-}"; shift 2 ;;
    --brute)       BRUTE_COUNT="${2:-}"; shift 2 ;;
    --no-latency)  LATENCY=0; shift ;;
    --latency-seconds) LATENCY_SECONDS="${2:-}"; shift 2 ;;
    --latency-rate)    LATENCY_RATE="${2:-}"; shift 2 ;;
    --no-pause)    PAUSE=0; shift ;;
    -q|--quiet)    QUIET=1; shift ;;
    -h|--help)     usage; exit 0 ;;
    *) printf 'Option inconnue : %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
done

for value_name in DOS_LINES PARALLEL SQLI_COUNT BRUTE_COUNT LATENCY_SECONDS LATENCY_RATE; do
  value="${!value_name}"
  case "$value" in ''|*[!0-9]*) printf '%s doit être un entier.\n' "$value_name" >&2; exit 2 ;; esac
done
[ "$PARALLEL" -gt 0 ] || { printf -- '--parallel doit être > 0.\n' >&2; exit 2; }
[ "$LATENCY_SECONDS" -gt 0 ] || { printf -- '--latency-seconds doit être > 0.\n' >&2; exit 2; }
[ "$LATENCY_RATE" -gt 0 ] || { printf -- '--latency-rate doit être > 0.\n' >&2; exit 2; }

if ! command -v curl >/dev/null 2>&1; then printf 'curl est requis.\n' >&2; exit 1; fi
if ! command -v xargs >/dev/null 2>&1; then printf 'xargs (findutils) est requis.\n' >&2; exit 1; fi

if [ -z "$BASE_URL" ]; then
  if [ -f "$ROOT/.env" ]; then
    PORT="$(sed -n 's/^NGINX_PORT=//p' "$ROOT/.env" | head -n 1)"
    BASE_URL="http://localhost:${PORT:-8080}"
  elif [ -f "$ROOT/../.env" ]; then
    PORT="$(sed -n 's/^NGINX_PORT=//p' "$ROOT/../.env" | head -n 1)"
    BASE_URL="http://localhost:${PORT:-8080}"
  else
    BASE_URL="http://nginx"
  fi
fi
BASE_URL="${BASE_URL%/}"

step() { printf '\n\033[1;36m▶ %s\033[0m\n' "$*"; }
info() { [ "$QUIET" -eq 1 ] || printf '  %s\n' "$*"; }
ok()   { printf '  \033[32m[OK]\033[0m   %s\n' "$*"; }
warn() { printf '  \033[33m[WARN]\033[0m %s\n' "$*"; }

TMPDIR_RUN="$(mktemp -d)"
API_CONTAINER="g5-api"
API_THROTTLED=0
restore_api() {
  if [ "$API_THROTTLED" -eq 1 ]; then
    docker update --cpus "$(nproc)" "$API_CONTAINER" >/dev/null 2>&1 || true
    API_THROTTLED=0
    info "CPU de $API_CONTAINER restauré ($(nproc) CPU, sans redémarrage)"
  fi
}
cleanup() {
  restore_api
  rm -rf "$TMPDIR_RUN"
}
trap cleanup EXIT
CODES="$TMPDIR_RUN/codes.txt"
LAT_CODES="$TMPDIR_RUN/latency_codes.txt"
: > "$CODES"
: > "$LAT_CODES"

count_codes() {
  local file="${1:-$CODES}"
  awk '
    BEGIN { total=0; ok=0; ko=0 }
    { total++; if ($1 ~ /^2/) ok++; else ko++ }
    END { printf "%d requêtes (2xx=%d, autres=%d)\n", total, ok, ko }
  ' "$file"
}

valid_count() {
  awk '/^[1-5][0-9][0-9]$/ { n++ } END { print n+0 }' "$CODES"
}

send_chunk() {
  local count="$1" ip="$2" path="$3" ua="$4"
  yes "$BASE_URL$path" | head -n "$count" > "$TMPDIR_RUN/chunk.txt"
  awk '{ print "-o", "/dev/null", $0 }' "$TMPDIR_RUN/chunk.txt" \
    | xargs -r -n 75 -P "$PARALLEL" \
      curl -sS -w '%{http_code}\n' --connect-timeout 2 --max-time 6 \
      -A "$ua" -H "X-Forwarded-For: $ip" >> "$CODES" 2>/dev/null || true
}

pause() {
  if [ "$PAUSE" -eq 1 ]; then
    printf '\n  \033[33m[PAUSE]\033[0m Appuyez sur Entrée pour continuer...'
    read -r _
  fi
}

step "Phase 0/5 — Vérification de la cible"
HEALTH="$(curl -sS -o /dev/null -w '%{http_code}' --connect-timeout 3 --max-time 5 "$BASE_URL/health" 2>/dev/null || true)"
if [ -z "$HEALTH" ] || [ "$HEALTH" = 000 ]; then
  warn "Cible injoignable : $BASE_URL"
  warn "Démarrez la stack (docker compose up -d) et vérifiez NGINX_PORT dans .env."
  exit 1
fi
ok "Cible $BASE_URL joignable (/health -> $HEALTH)"
if command -v docker >/dev/null 2>&1 && [ -f "$ROOT/docker-compose.yml" ]; then
  info "État des conteneurs :"
  docker compose -f "$ROOT/docker-compose.yml" ps --format 'table {{.Service}}\t{{.Status}}' 2>/dev/null || true
fi

IPS=(
  '8.8.8.8|US' '81.2.69.142|GB' '194.25.2.129|DE' '185.220.101.5|NL'
  '103.21.244.15|SG' '177.103.15.42|BR' '41.72.148.10|ZA' '212.102.47.19|FR'
  '91.240.118.172|RU' '193.32.162.20|JP'
)
UAS=(
  'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36'
  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15'
  'Mozilla/5.0 (X11; Ubuntu; Linux x86_64; rv:133.0) Gecko/20100101 Firefox/133.0'
  'curl/8.5.0'
)
PATHS=(
  '/' '/index.html' '/products?search=laptop' '/products?search=test'
  '/products?search=monitoring' '/products?search=casque'
)
BRUTE_PASSWORDS=(
  password123 admin123 letmein qwerty123 12345678 welcome1
  password1 test1234 iloveyou monkey123 dragon123 sunshine
  admin1234 secret123 changeme123 password12 123456789
  qwertyuiop abc123456 P@ssw0rd1 password2026
)

step "Phase 1/5 — Déni de service : $DOS_LINES requêtes (objectif ≥ 30 000 lignes)"
URLS="$TMPDIR_RUN/urls.txt"
: > "$URLS"
BASECOUNT=$(( DOS_LINES / ${#IPS[@]} ))
REMAINDER=$(( DOS_LINES % ${#IPS[@]} ))
for index in "${!IPS[@]}"; do
  ip="${IPS[$index]%%|*}"
  share=$(( BASECOUNT + (index < REMAINDER ? 1 : 0) ))
  [ "$share" -gt 0 ] || continue
  path="${PATHS[$(( RANDOM % ${#PATHS[@]} ))]}"
  ua="${UAS[$(( RANDOM % ${#UAS[@]} ))]}"
  send_chunk "$share" "$ip" "$path" "$ua"
  info "  IP $ip : $share requêtes -> $path"
done
VALID="$(valid_count)"
if [ "$VALID" -lt "$DOS_LINES" ]; then
  MISSING=$(( DOS_LINES - VALID ))
  info "  $MISSING requêtes à relancer (connexions échouées)"
  send_chunk "$MISSING" "${IPS[0]%%|*}" "${PATHS[0]}" "${UAS[0]}"
fi
FINAL_VALID="$(valid_count)"
ok "DoS terminé : $FINAL_VALID codes HTTP valides, soit $FINAL_VALID lignes attendues dans access.json"
info "  Détail : $(count_codes)"
info "Vérification du volume dans Nginx :"
if command -v docker >/dev/null 2>&1 && docker compose -f "$ROOT/docker-compose.yml" ps nginx >/dev/null 2>&1; then
  docker compose -f "$ROOT/docker-compose.yml" exec -T nginx sh -c 'wc -l < /var/log/nginx/access.json' 2>/dev/null || true
fi
pause

step "Phase 2/5 — Injection SQL (motifs visibles dans OpenSearch)"
SQLI_PAYLOADS=(
  "%27%20OR%201=1--"
  "%27%20UNION%20SELECT%20username,password%20FROM%20users--"
  "%27%20UNION%20SELECT%20NULL,NULL--"
  "1%27%20AND%20SLEEP(5)--"
  "1%20UNION%20SELECT%20table_name%20FROM%20information_schema.tables--"
  "admin%27%20OR%201=1%20LIMIT%201--"
)
for ((i = 0; i < SQLI_COUNT; i++)); do
  payload="${SQLI_PAYLOADS[$(( i % ${#SQLI_PAYLOADS[@]} ))]}"
  ip="${IPS[$(( i % ${#IPS[@]} ))]}"
  ip="${ip%%|*}"
  if [ $(( i % 3 )) -eq 0 ]; then
    ua='sqlmap/1.7.11#stable (https://sqlmap.org)'
  else
    ua="${UAS[$(( i % ${#UAS[@]} ))]}"
  fi
  code="$(curl -sS -o /dev/null -w '%{http_code}' --connect-timeout 2 --max-time 8 \
    -A "$ua" -H "X-Forwarded-For: $ip" \
    "$BASE_URL/products?search=$payload" 2>/dev/null || true)"
  printf '%s\n' "${code:-000}" >> "$CODES"
done
if curl --help all 2>/dev/null | grep -q -- '--request-target'; then
  code="$(curl -sS -o /dev/null -w '%{http_code}' --connect-timeout 2 --max-time 8 \
    -A 'sqlmap/1.7.11#stable (https://sqlmap.org)' -H "X-Forwarded-For: 185.220.101.5" \
    --request-target "/products?search=' OR 1=1--" "$BASE_URL/" 2>/dev/null || true)"
  printf '%s\n' "${code:-000}" >> "$CODES"
  info "  Requête avec espace littéral envoyée pour le motif exact : OR 1=1 (réponse 400 attendue)"
fi
ok "SQLi terminée : $(count_codes)"
info "  Motifs injectés : OR 1=1, UNION SELECT, SLEEP(5), information_schema, UA sqlmap"
pause

step "Phase 3/5 — Brute-force sur /login ($BRUTE_COUNT tentatives, IP unique)"
ATTACKER_IP='185.220.101.5'
for ((i = 0; i < BRUTE_COUNT; i++)); do
  password="${BRUTE_PASSWORDS[$(( i % ${#BRUTE_PASSWORDS[@]} ))]}"
  code="$(curl -sS -o /dev/null -w '%{http_code}' --connect-timeout 2 --max-time 5 \
    -H 'Content-Type: application/json' -H "X-Forwarded-For: $ATTACKER_IP" \
    -A 'hydra/9.5' -X POST \
    --data "{\"username\":\"admin\",\"password\":\"$password\"}" \
    "$BASE_URL/login" 2>/dev/null || true)"
  printf '%s\n' "${code:-000}" >> "$CODES"
done
ok "Brute-force terminé : $(count_codes)"
info "  IP source simulée : $ATTACKER_IP (seuil SEC-02 : > 20 statuts 401 en 1 min)"
pause

if [ "$LATENCY" -eq 0 ]; then
  step "Phase 4/5 — Latence INFRA-03 ignorée (--no-latency)"
elif ! command -v docker >/dev/null 2>&1; then
  warn "Docker absent : phase latence ignorée."
elif [ -z "$(docker ps --format '{{.Names}}' 2>/dev/null | grep -x "$API_CONTAINER" || true)" ]; then
  warn "Conteneur $API_CONTAINER absent : phase latence ignorée."
else
  step "Phase 4/5 — Latence INFRA-03 : CPU de $API_CONTAINER à 5 % (${LATENCY_SECONDS}s, ${LATENCY_RATE} req/s)"
  info "  Route /products (200 attendu) : ni bcrypt PostgreSQL ni 401 -> SEC-02 ne sonne pas."
  info "  curl --max-time 12s < proxy_read_timeout 15s : aucun 504 attendu."
  if docker update --cpus 0.05 "$API_CONTAINER" >/dev/null 2>&1; then
    API_THROTTLED=1
    end=$((SECONDS + LATENCY_SECONDS))
    while [ "$SECONDS" -lt "$end" ]; do
      for ((i = 0; i < LATENCY_RATE; i++)); do
        curl -sS -o /dev/null -w '%{http_code}\n' --connect-timeout 2 --max-time 12 \
          -H 'X-Forwarded-For: 196.200.1.7' -A 'curl/8.5.0 latence-INFRA03' \
          "$BASE_URL/products?search=latence" >> "$LAT_CODES" 2>/dev/null &
      done
      sleep 1
    done
    wait
    restore_api
    NANOCPUS="$(docker inspect "$API_CONTAINER" --format '{{.HostConfig.NanoCpus}}' 2>/dev/null || true)"
    ok "Latence terminée : $(count_codes "$LAT_CODES")"
    info "  CPU après restauration : NanoCpus=$NANOCPUS ($(nproc) CPU × 1000000000 attendu)"
    LAT_504="$(awk '$1==504 {n++} END {print n+0}' "$LAT_CODES")"
    LAT_401="$(awk '$1==401 {n++} END {print n+0}' "$LAT_CODES")"
    LAT_000="$(awk '$1=="000" {n++} END {print n+0}' "$LAT_CODES")"
    if [ "$LAT_504" -gt 0 ]; then warn "$LAT_504 réponses 504 pendant la latence."; else ok "Aucun 504 pendant la latence."; fi
    if [ "$LAT_401" -gt 0 ]; then warn "$LAT_401 réponses 401 pendant la latence."; else ok "Aucun 401 pendant la latence."; fi
    if [ "$LAT_000" -gt 0 ]; then warn "$LAT_000 requêtes abandonnées (code 499 dans Nginx) : réduire --latency-rate."; else ok "Aucune requête abandonnée."; fi
  else
    warn "Impossible de limiter le CPU de $API_CONTAINER : phase latence ignorée."
  fi
fi
pause

step "Phase 5/5 — Où vérifier la détection"
printf '  \033[1mDashboards\033[0m  : https://localhost:5601 -> Discover, index logs-nginx-*'
printf '\n'
printf '  Recherches utiles :\n'
printf '    uri: *UNION* or uri: *SLEEP* or uri: *information_schema* or user_agent: *sqlmap*\n'
printf '    query: *UNION* or query: *SLEEP* or query: *information_schema* or user_agent: *sqlmap*\n'
printf '    event: login_failed\n'
printf '    uri: "/login" and status: 401\n'
printf '    request_time:>1                         -> latence (INFRA-03)\n'
printf '    status:504                              -> doit rester vide\n'
printf '    (top 5 client_ip sur la dernière minute) -> pic de volume\n'
printf '  \033[1mAlertes\033[0m    : http://localhost:8025 (Mailpit) et le salon Discord\n'
printf '  \033[1mRésultat\033[0m   : %s | latence %s\n' "$(count_codes)" "$(count_codes "$LAT_CODES")"
printf '\n'
ok "Épreuve du feu terminée. Capturez les preuves (voir attacker/EPREUVE_DU_FEU.md)."
exit 0
