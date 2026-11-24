#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CERT_DIR="$ROOT/certs"
FORCE=0

for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    -h|--help)
      printf 'Usage : %s [--force]\n' "$0"
      printf 'Génère CA + certificats opensearch, admin, dashboards dans certs/.\n'
      exit 0
      ;;
    *)
      printf 'Option inconnue : %s\n' "$arg" >&2
      exit 2
      ;;
  esac
done

if ! command -v openssl >/dev/null 2>&1; then
  printf 'openssl est requis.\n' >&2
  exit 1
fi

mkdir -p "$CERT_DIR"
umask 077

CA_SUBJ="/CN=Groupe5 Root CA/O=Groupe5/C=BJ"
NODE_SUBJ="/CN=opensearch/OU=Monitoring/O=Groupe5/L=AbomeyCalavi/C=BJ"
ADMIN_SUBJ="/CN=admin/OU=Monitoring/O=Groupe5/L=AbomeyCalavi/C=BJ"
DASH_SUBJ="/CN=dashboards/OU=Monitoring/O=Groupe5/L=AbomeyCalavi/C=BJ"

FILES=(root-ca.crt root-ca.key opensearch.crt opensearch.key admin.crt admin.key dashboards.crt dashboards.key)
COMPLETE=1
for file in "${FILES[@]}"; do
  [ -s "$CERT_DIR/$file" ] || COMPLETE=0
done

if [ "$COMPLETE" -eq 1 ] && [ "$FORCE" -eq 0 ]; then
  printf 'Certificats déjà présents dans certs/ (utiliser --force pour les régénérer).\n'
  exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth,clientAuth\nsubjectAltName=DNS:opensearch,DNS:g5-opensearch,DNS:localhost,IP:127.0.0.1\n' > "$TMP/node.ext"
printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=clientAuth\nsubjectAltName=DNS:admin\n' > "$TMP/admin.ext"
printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth,clientAuth\nsubjectAltName=DNS:dashboards,DNS:localhost,IP:127.0.0.1\n' > "$TMP/dashboards.ext"

rm -f "$CERT_DIR/root-ca.srl"

openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$CERT_DIR/root-ca.key" 2>/dev/null
openssl req -new -x509 -key "$CERT_DIR/root-ca.key" -out "$CERT_DIR/root-ca.crt" \
  -days 3650 -sha256 -subj "$CA_SUBJ" \
  -addext 'basicConstraints=critical,CA:TRUE' \
  -addext 'keyUsage=critical,keyCertSign,cRLSign' \
  -addext 'subjectKeyIdentifier=hash'

for spec in "opensearch:$NODE_SUBJ:node" "admin:$ADMIN_SUBJ:admin" "dashboards:$DASH_SUBJ:dashboards"; do
  name="${spec%%:*}"
  rest="${spec#*:}"
  subject="${rest%:*}"
  ext="${rest##*:}"
  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$CERT_DIR/$name.key" 2>/dev/null
  openssl req -new -key "$CERT_DIR/$name.key" -out "$TMP/$name.csr" -subj "$subject"
  openssl x509 -req -in "$TMP/$name.csr" \
    -CA "$CERT_DIR/root-ca.crt" -CAkey "$CERT_DIR/root-ca.key" -CAcreateserial \
    -out "$CERT_DIR/$name.crt" -days 825 -sha256 -extfile "$TMP/$ext.ext"
done

chmod 644 "$CERT_DIR"/*.crt
chmod 600 "$CERT_DIR"/*.key

if [ "$(id -u)" -eq 0 ]; then
  chown 1000:1000 "$CERT_DIR"/*
elif [ "$(id -u)" -ne 1000 ]; then
  printf 'Attention : les clés appartiennent à l UID %s ; les conteneurs OpenSearch lisent avec l UID 1000.\n' "$(id -u)" >&2
  printf 'Si le démarrage échoue : sudo chown -R 1000:1000 certs/\n' >&2
fi

printf 'Certificats générés dans certs/ :\n'
printf '  CA          : root-ca.crt / root-ca.key\n'
printf '  Nœud        : opensearch.crt / opensearch.key\n'
printf '  Admin       : admin.crt / admin.key\n'
printf '  Dashboards  : dashboards.crt / dashboards.key\n'
printf 'DN admin (format OpenSSL) : %s\n' "$ADMIN_SUBJ"
printf 'DN nœud (format OpenSSL) : %s\n' "$NODE_SUBJ"
printf 'DN à déclarer dans opensearch.yml (format Java attendu par securityadmin) :\n'
printf '  C=BJ,L=AbomeyCalavi,O=Groupe5,OU=Monitoring,CN=admin\n'
printf '  C=BJ,L=AbomeyCalavi,O=Groupe5,OU=Monitoring,CN=opensearch\n'
printf 'Prochaine étape : docker compose up -d\n'
