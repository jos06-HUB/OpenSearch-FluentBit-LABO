# `templates/` — Mappings et cycle de vie des index

**Responsables : CHETANGNI Kenneth** et **TOBOULA Christ** (mappings) avec **MEDJA Jerry** (champs utiles aux dashboards)

## À livrer
- [x] **J2** — `logs-nginx.json` : index template pour `logs-nginx-*`
  - `status` → `integer`, `bytes_sent` → `long`, `request_time` → `float`
  - `uri`, `user_agent` → `text` + sous-champ `keyword` (recherche plein texte ET agrégations)
  - `client_ip` → `ip`, `client_geo.location` → **`geo_point`** (obligatoire pour la carte)
- [x] **J3** — Templates `logs-app-*`, `logs-system-*`, `metrics-*`
  - `logs-app.json` : `status` → `integer`, `duration_ms` et `sql_ms` → `float`, `client_ip` → `ip`
    (`ignore_malformed` : un faux X-Forwarded-For ne fait pas rejeter le log), `query` → `text` + `keyword`
  - `logs-system.json` : `host`, `ident`, `pid`, `priority`, `systemd_unit` → `keyword`, `message` → `text` + `keyword`
  - `metrics.json` : `cpu_p`, `user_p`, `system_p` et `cpuN.p_*` → `float` ; `Mem.*`, `Swap.*`,
    `read_size`, `write_size`, `eth0.rx/tx.*` → `long` ; `tag` (`metrics.cpu`, `metrics.mem`…) → `keyword`
- [ ] **J4** — `ism-retention.json` : politique ISM (suppression des index après 7 jours) — *non réalisé, recommandation du §8.4*
- [x] **J4** — Chargés automatiquement au démarrage par `scripts/setup.sh` (service `setup`, avant Fluent Bit)

## Terminé quand
Un index créé par Fluent Bit a les bons types (`GET logs-nginx-*/_mapping`) et la carte GeoIP s'affiche dans Dashboards.
Attention : un mapping ne s'applique qu'aux **nouveaux** index → supprimer les anciens après modification.

## Charger les templates à la main (secours)
Normalement inutile : le service `setup` les charge à chaque `docker compose up -d`, avant Fluent Bit.
Un template modifié ne s'applique qu'aux **nouveaux** index (supprimer l'index du jour pour tester) :
```bash
set -a; . ./.env; set +a
for t in logs-nginx logs-app logs-system metrics; do
  curl -s --cacert certs/root-ca.crt -u "admin:$OPENSEARCH_INITIAL_ADMIN_PASSWORD" -X PUT \
    "https://localhost:9200/_index_template/$t" \
    -H 'Content-Type: application/json' --data-binary "@templates/$t.json"; echo
done
# Vérifier les types :
curl -s --cacert certs/root-ca.crt -u "admin:$OPENSEARCH_INITIAL_ADMIN_PASSWORD" "https://localhost:9200/logs-app-*/_mapping?pretty"
```
