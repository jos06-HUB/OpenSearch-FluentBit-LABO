#!/usr/bin/env bash
# =====================================================================
#  Préparation d'une machine neuve — Groupe 5 (OpenSearch + Fluent Bit)
#
#  1. crée .env depuis .env.example avec des mots de passe forts aléatoires
#     (uniquement les valeurs A_REMPLACER ; un .env existant n'est jamais écrasé)
#  2. adapte .env à la machine : HOST_UID/HOST_GID, journal systemd si besoin
#  3. génère la CA et les certificats maison (scripts/gen-certs.sh)
#  4. vérifie la machine (scripts/preflight.sh : RAM, vm.max_map_count, ports)
#
#  Déploiement complet :
#    git clone <dépôt> && cd <dossier>
#    ./scripts/init.sh
#    docker compose up -d
#
#  Les mots de passe ne s'affichent jamais : ils sont dans .env (droits 600).
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")/.."

ok()   { printf '  [OK]   %s\n' "$1"; }
info() { printf '  [--]   %s\n' "$1"; }

# Mot de passe fort : 24 caractères aléatoires + majuscule, minuscule, chiffre et
# caractère spécial (politique d'OpenSearch). « _ » ne gêne ni le shell, ni sed, ni JSON.
genpass() {
  local r
  r="$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24 || true)"
  printf 'G5_%sx9' "$r"
}

printf '== 1/4 Fichier .env\n'
if [ -f .env ]; then
  info ".env existe déjà : il est conservé tel quel"
else
  umask 077
  cp .env.example .env
  n=0
  while IFS= read -r key; do
    sed -i "s|^${key}=A_REMPLACER.*|${key}=$(genpass)|" .env
    n=$((n + 1))
  done < <(sed -n 's/^\([A-Z_]*\)=A_REMPLACER.*/\1/p' .env.example)
  chmod 600 .env
  ok ".env créé : $n mots de passe forts générés (voir .env, jamais versionné)"
fi
if grep -q 'A_REMPLACER' .env; then
  printf '  [KO]   .env contient encore A_REMPLACER : corriger ces lignes.\n' >&2
  exit 1
fi

printf '== 2/4 Adaptation à la machine\n'
uid="$(id -u)"; gid="$(id -g)"
if [ "$uid" != 1000 ] || [ "$gid" != 1000 ]; then
  if ! grep -q '^HOST_UID=' .env; then
    printf 'HOST_UID=%s\nHOST_GID=%s\n' "$uid" "$gid" >> .env
    ok "HOST_UID=$uid et HOST_GID=$gid ajoutés (droits du service setup)"
  fi
else
  ok "utilisateur 1000:1000, valeurs par défaut"
fi
if [ ! -e /var/log/syslog ] && [ -d /var/log/journal ] \
   && grep -q '^SYSTEMD_JOURNAL_PATH=$' .env; then
  sed -i 's|^SYSTEMD_JOURNAL_PATH=$|SYSTEMD_JOURNAL_PATH=/var/log/host/journal|' .env
  ok "pas de /var/log/syslog : logs système lus dans le journal systemd"
else
  ok "logs système : réglage de .env conservé"
fi
if grep -q '^DISCORD_WEBHOOK_URL=$' .env; then
  info "DISCORD_WEBHOOK_URL vide : alertes par e-mail (Mailpit) seulement ; à remplir pour Discord"
fi

printf '== 3/4 Certificats\n'
./scripts/gen-certs.sh

printf '== 4/4 Vérification de la machine\n'
./scripts/preflight.sh
