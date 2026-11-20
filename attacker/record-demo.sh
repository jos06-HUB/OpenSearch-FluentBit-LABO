#!/usr/bin/env bash
set -uo pipefail

OUTPUT="${1:-$HOME/Vidéos/epreuve-du-feu.mp4}"
DURATION="${2:-0}"

if ! command -v ffmpeg >/dev/null 2>&1; then
  printf 'ffmpeg est requis : sudo apt install ffmpeg\n' >&2
  exit 1
fi
if [ -z "${DISPLAY:-}" ]; then
  printf 'DISPLAY n est pas défini (enregistrement X11 impossible).\n' >&2
  exit 1
fi

mkdir -p "$(dirname "$OUTPUT")"
printf 'Enregistrement : %s\n' "$OUTPUT"
printf 'Lancez scenario.sh dans une autre fenêtre, puis Ctrl+C ici pour terminer.\n'

ARGS=(-y -f x11grab -r 15 -i "$DISPLAY" -c:v libx264 -preset ultrafast -pix_fmt yuv420p)
[ "$DURATION" -gt 0 ] 2>/dev/null && ARGS+=(-t "$DURATION")
ffmpeg "${ARGS[@]}" "$OUTPUT"
