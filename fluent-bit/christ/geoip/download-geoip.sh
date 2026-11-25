#!/usr/bin/env bash
# Telecharge la base GeoIP libre DB-IP City Lite (non versionnee, voir .gitignore).
# City Lite (et non Country Lite) fournit city_name + latitude/longitude pour la carte.
# Si l'edition du mois en cours n'est pas encore publiee, on essaie les mois precedents.
set -uo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
OUTPUT="$DIR/dbip-city-lite.mmdb"
BASE_URL="https://download.db-ip.com/free"
MONTHS_BACK="${MONTHS_BACK:-2}"   # mois courant + N mois precedents (defaut : 2)
MIN_SIZE=100000                   # garde-fou contre une page d'erreur HTML

if [ -f "$OUTPUT" ]; then
  printf '  [OK]   Base deja presente : %s\n' "$OUTPUT"
  exit 0
fi
if ! command -v curl >/dev/null 2>&1; then printf 'curl est requis.\n' >&2; exit 1; fi
if ! command -v gzip >/dev/null 2>&1; then printf 'gzip est requis.\n' >&2; exit 1; fi

year="$(date -u +%Y)"
month="$(date -u +%m)"
tmp="$OUTPUT.tmp"
trap 'rm -f "$tmp"' EXIT

i=0
while [ "$i" -le "$MONTHS_BACK" ]; do
  m=$((10#$month - i))
  y=$year
  while [ "$m" -le 0 ]; do
    m=$((m + 12))
    y=$((y - 1))
  done
  mon="$(printf '%02d' "$m")"
  edition="${y}-${mon}"
  url="${BASE_URL}/dbip-city-lite-${edition}.mmdb.gz"
  printf 'Telechargement de %s\n' "$url"

  if curl -fsSL --connect-timeout 10 --max-time 180 "$url" | gzip -dc > "$tmp"; then
    size="$(wc -c < "$tmp" | tr -d '[:space:]')"
    if [ "$size" -ge "$MIN_SIZE" ]; then
      mv "$tmp" "$OUTPUT"
      printf '  [OK]   %s (edition %s, %s octets)\n' "$OUTPUT" "$edition" "$size"
      exit 0
    fi
    printf '  [..]   Edition %s invalide (%s octets), essai du mois precedent...\n' "$edition" "$size" >&2
  else
    printf '  [..]   Edition %s indisponible, essai du mois precedent...\n' "$edition" >&2
  fi
  rm -f "$tmp"
  i=$((i + 1))
done

printf '  [KO]   Aucune base DB-IP City Lite trouvee. Verifier %s ou augmenter MONTHS_BACK.\n' "$BASE_URL" >&2
printf '         Sans cette base, Fluent Bit redemarre en boucle : voir docs/INSTALLATION.md.\n' >&2
exit 1
