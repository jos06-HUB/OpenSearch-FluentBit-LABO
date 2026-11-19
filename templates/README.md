# `templates/` — Mappings et cycle de vie des index

**Responsables : CHETANGNI Kenneth** et **TOBOULA Christ** (mappings) avec **MEDJA Jerry** (champs utiles aux dashboards)

## À livrer
- [ ] **J2** — `logs-nginx.json` : index template pour `logs-nginx-*`
  - `status` → `integer`, `bytes_sent` → `long`, `request_time` → `float`
  - `uri`, `user_agent` → `text` + sous-champ `keyword` (recherche plein texte ET agrégations)
  - `client_ip` → `ip`, `client_geo.location` → **`geo_point`** (obligatoire pour la carte)
- [ ] **J3** — Templates `logs-app-*`, `logs-system-*`, `metrics-*`
- [ ] **J4** — `ism-retention.json` : politique ISM (suppression des index après 7 jours)
- [ ] **J4** — Chargés automatiquement au démarrage par `scripts/setup.sh`

## Terminé quand
Un index créé par Fluent Bit a les bons types (`GET logs-nginx-*/_mapping`) et la carte GeoIP s'affiche dans Dashboards.
Attention : un mapping ne s'applique qu'aux **nouveaux** index → supprimer les anciens après modification.
