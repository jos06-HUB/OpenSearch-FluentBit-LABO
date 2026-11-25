#!/usr/bin/env bash
# Telecharge la base GeoIP libre DB-IP City Lite (non versionnee, voir .gitignore).
# City Lite (et non Country Lite) fournit city_name + latitude/longitude pour la carte.
set -uo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
MONTH="$(date +%Y-%m)"
URL="https://download.db-ip.com/free/dbip-city-lite-${MONTH}.mmdb.gz"
OUTPUT="$DIR/dbip-city-lite.mmdb"

if [ -f "$OUTPUT" ]; then
  printf '  [OK]   Base deja presente : %s\n' "$OUTPUT"
  exit 0
fi
if ! command -v curl >/dev/null 2>&1; then printf 'curl est requis.\n' >&2; exit 1; fi
if ! command -v gzip >/dev/null 2>&1; then printf 'gzip est requis.\n' >&2; exit 1; fi

printf 'Telechargement de %s\n' "$URL"
if curl -fsSL --connect-timeout 10 --max-time 180 "$URL" | gzip -dc > "$OUTPUT.tmp"; then
  mv "$OUTPUT.tmp" "$OUTPUT"
  printf '  [OK]   %s (%s octets)\n' "$OUTPUT" "$(wc -c < "$OUTPUT")"
else
  rm -f "$OUTPUT.tmp"
  printf '  [KO]   Telechargement impossible. Essayer un mois anterieur dans l URL.\n' >&2
  exit 1
fi
