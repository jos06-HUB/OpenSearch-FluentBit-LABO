# Partie de TOBOULA Christ — collecte complémentaire (binôme de Kenneth)

Ces fichiers sont des **snippets à intégrer dans `fluent-bit/fluent-bit.yaml`** par Kenneth
(qui porte la configuration de référence : input Nginx + output OpenSearch). Ils couvrent la
partie qui m'est attribuée dans `fluent-bit/README.md` : GeoIP, logs système/conteneurs et
métriques USE. Ils ne modifient pas le service `fluent-bit` de `docker-compose.yml`.

## 1. GeoIP (J3) — intégré dans `fluent-bit.yaml`

1. Télécharger la base libre **DB-IP City Lite** : `./fluent-bit/christ/geoip/download-geoip.sh`
   → `fluent-bit/christ/geoip/dbip-city-lite.mmdb` (fichier **non versionné**, voir `.gitignore`).
   À faire **avant** `docker compose up -d` : le filtre `geoip2` ouvre la base au démarrage ;
   si elle manque, **Fluent Bit redémarre en boucle**. Le script essaie le mois courant puis
   les deux mois précédents si l'édition n'est pas encore publiée (`MONTHS_BACK`).
   City Lite (et non Country Lite) fournit la ville et les coordonnées nécessaires à la carte.
2. `christ/config/geoip.yaml` est intégré dans la section `filters` de `fluent-bit.yaml`
   (filtres `geoip2` puis deux `nest` pour obtenir des objets imbriqués).
3. Le dossier est monté en lecture seule dans `docker-compose.yml` (service `fluent-bit`) :
   ```yaml
   - ./fluent-bit/christ/geoip:/fluent-bit/geoip:ro
   ```
4. Le mapping est déjà dans `templates/logs-nginx.json` (PR de Kenneth) : `client_geo.location`
   est un **`geo_point`**, sinon la carte ne s'affiche pas. `christ/config/geoip-mapping.json`
   conserve un mapping équivalent de référence.
5. La lookup porte sur **`client_ip`** : Nginx applique déjà `real_ip_header X-Forwarded-For`,
   donc `client_ip` contient les IP publiques simulées par `scenario.sh`. Résultat :
   `client_geo.country_name`, `client_geo.city_name` et `client_geo.location`.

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
