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
- [x] **J2** — Output OpenSearch : `tls On`, vérification de la CA, utilisateur `fluentbit_writer` (avec Marlyse), `Suppress_Type_Name On`, `Retry_Limit`, buffer disque (`storage.path`)
  - Fait (Kenneth) : `tls on`, `suppress_type_name on`, `retry_limit 10`, tampon disque 256 Mo. Pas de `generate_id` : il donne le même identifiant à deux visites identiques dans la même seconde, et OpenSearch n'en garde qu'une (perte de logs pendant le DoS)
  - Fait (Marlyse) : `tls.verify on` + `tls.ca_file` (CA maison), compte `fluentbit_writer`
- [x] **J3** — Filtre `geoip2` sur **`client_ip`** (base libre **DB-IP City Lite** `.mmdb` dans
  `fluent-bit/christ/geoip/`, non versionnée — script de téléchargement) → `client_geo.country_name`,
  `client_geo.city_name` et `client_geo.location` (`geo_point`) ; intégré dans `fluent-bit.yaml`
  avec les filtres `nest`. À télécharger avant `docker compose up -d` (voir `docs/INSTALLATION.md`).
- [x] **J3** — Input `forward` (24224) : logs de l'API via `logging: driver: fluentd` → `logs-app-*`
  - Le JSON de l'API arrive en texte dans `log` : filtre `parser` → `status`, `route`, `duration_ms`, `event`… ;
    les lignes non JSON (démarrage de gunicorn) sont gardées dans `message`
- [x] **J3** — Logs système de l'hôte (`/var/log/host/auth.log`, `syslog`) en lecture seule → `logs-system-*`
  - Formats récent (`2026-11-24T10:44:01+01:00 hote sshd[812]: …`) et classique (`Nov 24 10:44:01 …`)
  - Linux sans fichier syslog (Kali, Fedora…) : journal systemd, activé par `SYSTEMD_JOURNAL_PATH=/var/log/host/journal`
    dans `.env`. Laissé vide (Windows, Mac) : rien n'est lu mais Fluent Bit démarre (un chemin absent l'arrêterait)
- [x] **J3** — Métriques USE pour Jerry/Klervie : inputs `cpu`, `mem`, `disk`, `netif` → `metrics-*` (toutes les 10 s, champ `tag`)
  - `cpu`, `mem` et `disk` mesurent toute la machine ; `netif` ne mesure que l'interface `eth0` du conteneur
    (le plugin ne sait pas lire `/host/proc`)
  - Nécessite le droit `metrics-*` pour `fluentbit_writer` (Marlyse), sinon 403
- [x] **J3** — Filtres d'enrichissement : champ `service` (api, host) et `source` ; filtre `grep` qui retire `/health` (`env` et `host` non ajoutés : une seule machine)
  - Fait : `grep` sur `/health` côté API (sondes de santé de Docker) ; côté Nginx le filtre est une simple sécurité, `/health` n'y étant déjà pas journalisé (`access_log off`) ; champ `service` (`api`, `host`)
- [x] Rapport : **Analyse des logs collectés** (schéma du pipeline, exemple de log avant/après parsing)

## Terminé quand
- Dans Dashboards → *Discover*, les index `logs-nginx-*` reçoivent les requêtes en quelques secondes
- `status` est un nombre, `request_time` un décimal, `client_geo.location` un `geo_point` (voir `templates/`)
- Le pic de 30 000 lignes du scénario arrive **sans perte** (comparer le nombre de lignes et de documents)
