# `fluent-bit/` — Collecte, Ingestion & Sondes

**Responsable : CHETANGNI Kenneth** · En binôme avec : **TOBOULA Christ** · Secours : GANSE Gille-Christ

> Partage proposé : Kenneth → input Nginx, output OpenSearch, templates ; Christ → GeoIP, logs système/conteneurs, métriques
> (Christ connaît ainsi exactement les champs sur lesquels ses alertes vont porter).
**Objectif :** collecter, parser et enrichir les logs **système** et **conteneurs**, avec GeoIP, et les envoyer à OpenSearch en TLS.

## Déjà en place
Nginx écrit ses logs d'accès en **JSON** dans le volume `nginx_logs` (`/var/log/nginx/access.json`).
Champs : `time`, `client_ip`, `x_forwarded_for`, `method`, `uri`, `status`, `bytes_sent`, `request_time`, `upstream_response_time`, `user_agent`…

## À livrer
- [x] **J2** — Service `fluent-bit` dans `docker-compose.yml` (image `fluent/fluent-bit:5.1.5`, réseau `monitoring`, volume `nginx_logs` en lecture seule) — fait par Précieux : squelette `fluent-bit.yaml` (lecture Nginx + sortie `stdout` provisoire), tampon disque, santé sur `127.0.0.1:2020`
- [x] **J2** — `fluent-bit.yaml` : input `tail` sur `access.json` + parser JSON + output `opensearch` → index `logs-nginx-AAAA.MM.JJ`
- [ ] **J2** — Output OpenSearch : `tls On`, vérification de la CA, utilisateur `fluentbit_writer` (avec Marlyse), `Suppress_Type_Name On`, `Retry_Limit`, buffer disque (`storage.path`)
  - Fait (Kenneth) : `tls on`, `suppress_type_name on`, `retry_limit 10`, tampon disque 256 Mo. Pas de `generate_id` : il donne le même identifiant à deux visites identiques dans la même seconde, et OpenSearch n'en garde qu'une (perte de logs pendant le DoS)
  - Reste (avec Christ, dès les certificats et le compte de Marlyse) : `tls.verify on` + `tls.ca_file`, compte `fluentbit_writer` dans `.env`
- [ ] **J3** — Filtre `geoip2` sur l'IP client (base libre DB-IP Lite `.mmdb` dans `geoip/`, non versionnée — script de téléchargement)
- [ ] **J3** — Input `forward` (24224) : logs de l'API et de la BDD via `logging: driver: fluentd` → `logs-app-*`
- [ ] **J3** — Logs système de l'hôte (`/var/log/auth.log`, `syslog`) en lecture seule → `logs-system-*`
- [ ] **J3** — Métriques USE pour Jerry/Klervie : inputs `cpu`, `mem`, `disk`, `netif` → `metrics-*`
- [ ] **J3** — Filtres d'enrichissement : `service`, `env`, `host` ; filtre `grep` pour retirer le bruit (`/health`)
- [ ] Rapport : **Analyse des logs collectés** (schéma du pipeline, exemple de log avant/après parsing)

## Terminé quand
- Dans Dashboards → *Discover*, les index `logs-nginx-*` reçoivent les requêtes en quelques secondes
- `status` est un nombre, `request_time` un décimal, `client_geo.location` un `geo_point` (voir `templates/`)
- Le pic de 30 000 lignes du scénario arrive **sans perte** (comparer le nombre de lignes et de documents)
