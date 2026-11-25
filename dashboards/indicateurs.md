# Indicateurs — Vue Direction & Vue Exploitation

**Rédacteur :** MEDJA Jerry (Vue Exploitation, exports) · **Appui :** AKIBODE Klervie (Vue Direction, recherches sauvegardées)
**Sources :** logs Nginx JSON (`logs-nginx-*`), logs applicatifs (`logs-app-*`), métriques Fluent Bit (`metrics-*`)

**SLO retenus :** 99 % des requêtes en moins de 500 ms · disponibilité ≥ 99,5 %

---

## 1. Champs disponibles (contrat avec la collecte)

| Champ | Type attendu | Origine | Utilisé pour |
|---|---|---|---|
| `@timestamp` | date | Fluent Bit | axe temps de tous les panneaux |
| `time` | date (ISO8601) | Nginx | secours si `@timestamp` absent |
| `client_ip` | ip | Nginx (`$remote_addr`) | top IP, brute-force, carte |
| `x_forwarded_for` | keyword | Nginx | IP réelle derrière proxy |
| `method` | keyword | Nginx | filtrage |
| `uri` | text + keyword | Nginx | top URL, détection SQLi |
| `status` | **integer** | Nginx | taux d'erreur, codes HTTP |
| `bytes_sent` | long | Nginx | volume |
| `request_time` | **float** | Nginx | latence p50/p95/p99 |
| `user_agent` | text + keyword | Nginx | top UA, détection sqlmap |
| `client_geo.location` | **geo_point** | filtre GeoIP | carte mondiale |
| `client_geo.country_name` | keyword | filtre GeoIP | top pays |
| `query` | text + keyword | API (`logs-app-*`) | détection SQLi (chaîne **décodée**) |
| `event` | keyword | API (`logs-app-*`) | `login_failed` / `login_success` |
| `duration_ms`, `sql_ms` | float | API (`logs-app-*`) | latence applicative / base de données |

> Point de vigilance : `real_ip_header X-Forwarded-For` doit rester actif dans Nginx, sinon
> `client_ip` vaut l'IP de la passerelle Docker et la carte/top IP sont inexploitables.

---

## 2. Méthodes appliquées

- **RED** (Rate, Errors, Duration) : appliqué aux logs HTTP Nginx et applicatifs.
- **USE** (Utilization, Saturation, Errors) : appliqué aux hôtes, à partir des métriques
  Fluent Bit (`metrics-*`).
- **Golden Signals** : saturation et latence servent d'arbitrage pour la Vue Direction.

---

## 3. Tableau des indicateurs

| # | Indicateur | Méthode | Formule / requête | Champ(s) | Seuil / cible | Panneau | Vue |
|---|---|---|---|---|---|---|---|
| 1 | Débit de requêtes | RED — Rate | `count(*)` par minute | `@timestamp` | — | Courbe de volume | Exploitation |
| 2 | Volume anormal (DoS) | RED — Rate | `count(*)` / min vs médiane 24 h | `@timestamp` | **> 2000 / min** (INFRA-01) | Courbe de débit (lecture du pic) | Exploitation |
| 3 | Taux d'erreurs serveur | RED — Errors | `count(status:[500 TO 599]) / count(*)` | `status` | **> 5 %** (INFRA-02) | Codes HTTP dans le temps (Exploitation) ; gros chiffre Disponibilité (Direction) | Les deux |
| 4 | Échecs de connexion (brute-force) | RED — Errors | `uri:"/login" AND status:401` par `client_ip` (Nginx) — ou `event:login_failed` par `client_ip` (API) | `uri`, `status`, `client_ip`, `event` | **> 20 / min / IP** (SEC-02) | Table « Requêtes suspectes » (IP et URL) et « Top 10 URL en erreur » | Exploitation |
| 5 | Latence | RED — Duration | percentiles 50/95/99 de `request_time` | `request_time` | **p95 > 1 s** (INFRA-03) | Courbe de latence avec ligne de seuil à 1 s | Exploitation |
| 6 | Requêtes suspectes (SQLi) | Sécurité | `uri:(*UNION* OR *SELECT* OR *SLEEP* OR *information_schema*) OR uri.keyword:*1=1* OR user_agent:*sqlmap*` (Nginx) ; `query:(*UNION* OR *SELECT* OR *SLEEP* OR *information_schema*) OR query.keyword:*1=1*` (API, texte décodé ; `*1=1*` ne marche que sur le sous-champ `keyword`) | `uri`, `query`, `user_agent` | **≥ 5 / min** (SEC-01) | Table + compteur | Exploitation |
| 7 | Top 10 IP sources | RED — Rate | `terms` sur `client_ip` | `client_ip` | — | Barres horizontales | Exploitation |
| 8 | Top 10 URL en erreur | RED — Errors | `terms` sur `uri.keyword` filtré `status >= 400` (4xx et 5xx) | `uri`, `status` | — | Barres horizontales | Exploitation |
| 9 | Top User-Agents | RED — Rate | `terms` sur `user_agent` | `user_agent` | — | Table | Exploitation |
| 10 | Carte des visiteurs | Métier | `geohash` sur `client_geo.location` ; Exploitation : requêtes suspectes seulement (SEC-01 / SEC-02), Direction : toutes les requêtes | `client_geo.location` | — | Carte | Les deux |
| 11 | Disponibilité | SLO | `1 − (5xx / total)` | `status` | **≥ 99,5 %** | Gros chiffre | Direction |
| 12 | Respect du SLO | SLO | `% de docs avec request_time < 0.5` | `request_time` | **≥ 99 %** | Gros chiffre | Direction |
| 13 | Requêtes malveillantes détectées | Métier | `count(*)` des docs matchant les motifs SEC-01 / SEC-02 (compte des requêtes, pas des incidents) | `uri`, `user_agent`, `status` | — | Compteur | Direction |
| 14 | CPU / RAM / disque | USE | dernière valeur des métriques | `metrics-*` | à définir | Courbes CPU et RAM (%), un seul panneau | Exploitation |
| 15 | Saturation réseau | USE | débit `netif` | `metrics-*` | à définir | non affiché pour l'instant | Exploitation |

---

## 4. État des dépendances

- **USE (1, 14, 15)** : l'index `metrics-*` existe (inputs `cpu`, `mem`, `disk`, `netif`).
  CPU et RAM sont affichés ; **le disque et le réseau ne le sont pas encore**, faute de seuil
  défini pour les lire. La saturation n'est donc pas mesurée.
- **Carte et top IP (7, 10)** : disponibles, `client_geo.location` est alimenté par le filtre
  GeoIP. Le fond de carte dépend du service de cartes d'OpenSearch (voir rapport §5.6).
- **Brute-force (4)** : mesuré sur Nginx (`/login` en 401) ; le champ `event` de l'API reste
  disponible dans `logs-app-*`.

---

## 5. Règles de conception des deux dashboards

1. **Vue Direction** : 5 à 6 panneaux, gros chiffres, seuils vert/orange/rouge, aucune
   requête visible. Public : direction, non-technicien.
2. **Vue Exploitation** : dense, filtrable par `status`, `client_ip`, `uri` ; permet
   d'isoler une attaque en moins de 30 secondes pendant l'Épreuve du feu.
3. Chaque panneau porte une **unité** et une **fenêtre de temps** explicites
   (ex. « requêtes/min — 15 dernières minutes »).
4. Les seuils des panneaux sont **alignés** sur ceux des moniteurs d'alerte
   (`alerting/README.md`) : un dashboard ne doit jamais contredire une alerte.
5. Les 2 dashboards sont exportés en NDJSON dans `dashboards/saved_objects/` et
   rechargés par `scripts/setup.sh` (Monitoring as Code).
