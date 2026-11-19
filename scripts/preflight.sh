#!/usr/bin/env bash
# Vérifie qu'une machine est prête à lancer la stack (à exécuter avant docker compose up -d)
set -u

ok()   { printf '  \033[32m[OK]\033[0m   %s\n' "$1"; }
warn() { printf '  \033[33m[WARN]\033[0m %s\n' "$1"; }
fail() { printf '  \033[31m[KO]\033[0m   %s\n' "$1"; ERR=1; }
ERR=0

cd "$(dirname "$0")/.." || exit 1
echo "== Pré-vérification Groupe 5 (OpenSearch + Fluent Bit)"

# 1. Docker et Compose
if command -v docker >/dev/null 2>&1; then ok "Docker : $(docker --version | cut -d, -f1)"; else fail "Docker absent (voir docs/INSTALLATION.md)"; fi
if docker compose version >/dev/null 2>&1; then ok "Docker Compose : $(docker compose version --short)"; else fail "Plugin docker compose absent"; fi
if docker info >/dev/null 2>&1; then ok "Accès au démon Docker"; else fail "Impossible de joindre Docker (groupe docker ? sudo usermod -aG docker \$USER puis reconnexion)"; fi

# 2. vm.max_map_count (sinon OpenSearch s'arrête au démarrage)
MMC=$(sysctl -n vm.max_map_count 2>/dev/null || echo 0)
if [ "$MMC" -ge 262144 ]; then
  ok "vm.max_map_count = $MMC"
else
  warn "vm.max_map_count = $MMC (< 262144) : correction avec sudo..."
  if sudo sysctl -w vm.max_map_count=262144 >/dev/null && \
     echo 'vm.max_map_count=262144' | sudo tee /etc/sysctl.d/99-opensearch.conf >/dev/null; then
    ok "vm.max_map_count corrigé (permanent)"
  else
    fail "Corriger à la main : sudo sysctl -w vm.max_map_count=262144"
  fi
fi

# 3. Mémoire disponible
AVAIL_MB=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)
if [ "$AVAIL_MB" -ge 4096 ]; then ok "RAM disponible : ${AVAIL_MB} Mo"
elif [ "$AVAIL_MB" -ge 3072 ]; then warn "RAM disponible : ${AVAIL_MB} Mo (juste : fermer navigateur/applications lourdes)"
else fail "RAM disponible : ${AVAIL_MB} Mo (il faut ~3,5 Go libres)"; fi

# 4. Fichier .env
if [ -f .env ]; then
  if grep -q 'A_REMPLACER' .env; then fail ".env contient encore des valeurs A_REMPLACER"; else ok ".env présent et personnalisé"; fi
else
  fail ".env absent : cp .env.example .env puis remplacer les mots de passe"
fi

# 5. Ports libres
NGINX_PORT=$( (grep -E '^NGINX_PORT=' .env 2>/dev/null || echo NGINX_PORT=8080) | cut -d= -f2)
for p in 5601 8025 "${NGINX_PORT:-8080}" 9200; do
  if ss -ltn 2>/dev/null | awk '{print $4}' | grep -qE "[:.]$p\$"; then
    if docker compose ps --format '{{.Ports}}' 2>/dev/null | grep -q ":$p->"; then ok "Port $p utilisé par notre stack"; else fail "Port $p déjà utilisé par un autre programme (pour Nginx : changer NGINX_PORT dans .env)"; fi
  else ok "Port $p libre"; fi
done

echo
if [ "$ERR" -eq 0 ]; then echo "Machine prête -> docker compose up -d"; else echo "Corriger les points [KO] ci-dessus avant de lancer la stack."; fi
exit "$ERR"
