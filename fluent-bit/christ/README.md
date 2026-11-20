# Partie de TOBOULA Christ — collecte complémentaire (binôme de Kenneth)

Ces fichiers sont des **snippets à intégrer dans `fluent-bit/fluent-bit.yaml`** par Kenneth
(qui porte la configuration de référence : input Nginx + output OpenSearch). Ils couvrent la
partie qui m'est attribuée dans `fluent-bit/README.md` : GeoIP, logs système/conteneurs et
métriques USE. Ils ne modifient pas le service `fluent-bit` de `docker-compose.yml`.

## 1. GeoIP (J3)

1. Télécharger la base libre : `./fluent-bit/christ/geoip/download-geoip.sh`
   → `fluent-bit/christ/geoip/dbip-country-lite.mmdb` (fichier **non versionné**, voir `.gitignore`).
2. Intégrer `christ/config/geoip.yaml` dans la section `filters` de `fluent-bit.yaml`.
3. Monter la base dans le conteneur (snippet `docker-compose.yml`, à intégrer par Précieux) :
   ```yaml
   volumes:
     - ./fluent-bit/christ/geoip/dbip-country-lite.mmdb:/fluent-bit/geoip/dbip-country-lite.mmdb:ro
   ```
4. Appliquer `christ/config/geoip-mapping.json` comme template sur `logs-nginx-*` :
   `client_geo.location` doit être un **`geo_point`**, sinon la carte ne s'affiche pas.
5. Le filtre lit `x_forwarded_for` (les IP publiques simulées par `scenario.sh`). Si Kenneth
   active `real_ip_header X-Forwarded-For` dans Nginx, basculer `record` sur `client_ip`.

## 2. Logs applicatifs et base (J3)

- Intégrer `christ/config/forward.yaml` dans la section `inputs` (port 24224, tag `app.*`).
- Sortie associée : index `logs-app-YYYY.MM.DD`.
- Dans `docker-compose.yml`, les services `api` et `db` doivent utiliser le driver `fluentd` :
  ```yaml
  logging:
    driver: fluentd
    options:
      fluentd-address: 127.0.0.1:24224
      tag: app.{{.Name}}
  ```
  À valider avec Kenneth et Précieux (le driver `fluentd` doit être disponible dans Docker).

## 3. Logs système (J3)

- Intégrer `christ/config/system.yaml` (tags `system.auth`, `system.syslog`, parser `syslog`).
- Monter les fichiers de l'hôte en lecture seule :
  ```yaml
  - /var/log/auth.log:/host/var/log/auth.log:ro
  - /var/log/syslog:/host/var/log/syslog:ro
  ```
  Sur une machine sans ces fichiers (WSL2), neutraliser ces deux inputs plutôt que de laisser
  Fluent Bit en erreur. Sortie : index `logs-system-YYYY.MM.DD`.

## 4. Métriques USE (J3, pour Jerry/Klervie)

- Intégrer `christ/config/metrics.yaml` : inputs `cpu`, `mem`, `disk`, `netif`.
- Sortie : index `metrics-YYYY.MM.DD`, rétention courte (ISM à voir avec Précieux).
- Ces métriques alimentent les indicateurs 1, 14 et 15 de `dashboards/indicateurs.md`.

## 5. Enrichissement et bruit (J3)

- Intégrer `christ/config/enrichment.yaml` : ajout de `service`, `env`, `host`, et exclusion
  de `/health` (sinon les healthchecks polluent les volumes et faussent INFRA-01).

## 6. Vérification

Après intégration par Kenneth et `docker compose restart fluent-bit` :
```bash
curl -sk -u "admin:$PASS" https://localhost:9200/_cat/indices/logs-*?v
curl -sk -u "admin:$PASS" https://localhost:9200/logs-nginx-*/_count
```
Le pic de 30 000 lignes de `scenario.sh` doit arriver **sans perte** dans `logs-nginx-*`.
Les alertes (voir `alerting/README.md`) portent sur `logs-nginx-*` et supposent les champs
`@timestamp`, `status`, `uri.keyword`, `user_agent` et `client_ip` correctement typés.
