#!/usr/bin/env bash
# Vidéo de secours de l'Épreuve du feu.
#
#   ./attacker/record-demo.sh                      enregistre l'écran (ou explique comment)
#   ./attacker/record-demo.sh FICHIER.mkv          idem, vers ce fichier (X11 seulement)
#   ./attacker/record-demo.sh --verifier FICHIER   vérifie qu'une vidéo n'est pas noire
#
# Sous Wayland (GNOME récent, Kali, Ubuntu…), ffmpeg x11grab n'enregistre que du NOIR :
# le script indique alors comment utiliser l'enregistreur d'écran du bureau.
set -uo pipefail

need_ffmpeg() {
  command -v ffmpeg >/dev/null 2>&1 && return 0
  printf 'ffmpeg est requis : sudo apt install ffmpeg\n' >&2
  exit 1
}

# --- Vérification d'une vidéo : part de temps noire -----------------------------
if [ "${1:-}" = "--verifier" ]; then
  need_ffmpeg
  FILE="${2:-}"
  [ -f "$FILE" ] || { printf 'Fichier introuvable : %s\n' "$FILE" >&2; exit 1; }
  TOTAL="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$FILE" 2>/dev/null)"
  NOIR="$(ffmpeg -hide_banner -nostats -i "$FILE" -vf blackdetect=d=1:pic_th=0.98 -an -f null - 2>&1 \
    | sed -n 's/.*black_duration:\([0-9.]*\).*/\1/p' | awk '{s+=$1} END {printf "%.0f", s}')"
  printf 'Durée : %s s, dont %s s entièrement noires.\n' "$(awk -v t="${TOTAL:-0}" 'BEGIN {printf "%d", t}')" "${NOIR:-0}"
  if awk -v n="${NOIR:-0}" -v t="${TOTAL:-0}" 'BEGIN {exit !(t > 0 && n / t > 0.5)}'; then
    printf "VIDÉO NOIRE : l’enregistrement n’a pas filmé l’écran (Wayland ?). À refaire.\n" >&2
    exit 2
  fi
  printf "OK : la vidéo montre bien l’écran.\n"
  exit 0
fi

# --- Wayland : ffmpeg ne peut pas filmer l'écran -------------------------------
if [ "${XDG_SESSION_TYPE:-}" = "wayland" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; then
  cat <<'EOF'
Session Wayland détectée : ffmpeg (x11grab) n'y enregistrerait que du noir.
Utiliser l'enregistreur d'écran du bureau :

  GNOME (Kali, Ubuntu, Debian) :
    1. Ouvrir Mailpit, les deux tableaux de bord (rafraîchissement 5 s) et Discord (#alertes).
    2. Touche « Impr écran » -> icône caméra (vidéo) -> « Écran » -> bouton rond.
    3. Dans un terminal : ./scenario.sh --no-pause   (environ 14 minutes)
    4. Passer d'une fenêtre à l'autre avec Alt+Tab pendant les phases.
    5. Arrêter avec le bouton rouge en haut à droite, quand INFRA-02 est arrivée.
    -> fichier dans ~/Vidéos/Captures vidéo/ (ou ~/Videos/Screencasts/)

  Autres bureaux : OBS Studio (source « Capture d'écran (PipeWire) »).

Attendre 10 minutes après un scénario précédent (throttling des alertes).
Ensuite, vérifier : ./attacker/record-demo.sh --verifier "<fichier>"
EOF
  exit 0
fi

# --- X11 : enregistrement par ffmpeg --------------------------------------------
need_ffmpeg
if [ -z "${DISPLAY:-}" ]; then
  printf "DISPLAY n’est pas défini : aucun écran à enregistrer.\n" >&2
  exit 1
fi
OUTPUT="${1:-$HOME/Vidéos/epreuve-du-feu.mkv}"
mkdir -p "$(dirname "$OUTPUT")"
printf 'Enregistrement : %s\n' "$OUTPUT"
printf 'Lancez ./scenario.sh --no-pause dans une autre fenêtre, puis « q » ici pour terminer.\n'
# 1080p, 15 images/s ; .mkv écrit au fil de l'eau (lisible même si l'enregistrement est coupé)
ffmpeg -y -f x11grab -framerate 15 -i "$DISPLAY" -vf scale=1920:-2 \
  -c:v libx264 -preset veryfast -crf 28 -pix_fmt yuv420p "$OUTPUT"
printf '\nVérification :\n'
"$0" --verifier "$OUTPUT"
