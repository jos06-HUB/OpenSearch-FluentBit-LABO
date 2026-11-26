# Tests de recette — Groupe 5

Liste des tests à passer sur **chaque nouvelle machine** et **avant chaque démonstration**.
Chaque test donne la commande, le résultat attendu et le dernier résultat obtenu.

**Campagne n° 1 — 26/11/2026, installation vierge** : Kali Linux, 16 Go de RAM, 8 cœurs,
Docker 28.5, Compose 2.40. Clone neuf du dépôt dans un dossier vide (ni `.env`, ni certificats,
ni base GeoIP), projet Compose séparé (volumes vides).
Les tests T07 à T13 et T17 ont été passés le même jour sur la stack du chef d'équipe, qui
fait tourner exactement le même code ; T09 et T23 dans le navigateur, le 25/11.

**Campagne n° 2 — à faire sur un second PC** (rôle 7, Kenneth) : même liste, en suivant
**uniquement** le README, et noter chaque blocage dans la colonne « Remarque ».

## 1. Installation

| # | Test | Commande | Attendu | 26/11 |
|---|---|---|---|---|
| T01 | Clone | `git clone … && cd …` | Dossier sans `.env`, `certs/` vide | ✅ |
| T02 | Préparation | `./scripts/init.sh` | `.env` créé (droits 600, aucun `A_REMPLACER`), certificats générés, pré-vérification `[OK]` | ✅ en 1 s, 7 mots de passe générés |
| T03 | Relance sans danger | `./scripts/init.sh` une 2e fois | « .env existe déjà », certificats « déjà présents », rien n'est écrasé | ✅ empreintes de `.env` et de la CA identiques |
| T04 | Démarrage | `docker compose up -d` | Retour sans erreur | ✅ en **3 min 53** (construction des images + base GeoIP de 127 Mo) |
| T05 | État des services | `docker compose ps -a` | 7 services `healthy` / `Up`, `security-setup` et `setup` en `Exited (0)` | ✅ |
| T06 | Provisioning | `docker compose logs setup` | GeoIP, 4 templates, 4 fichiers NDJSON, canaux et 5 moniteurs `[OK]` ; « tout est provisionné » | ✅ (Discord ignoré proprement : webhook vide) |

## 2. Sécurité

| # | Test | Commande | Attendu | 26/11 |
|---|---|---|---|---|
| T07 | Pas de compte par défaut | `curl -k -u admin:admin https://localhost:9200` | `401` | ✅ |
| T08 | TLS vérifié | `curl --cacert certs/root-ca.crt -u admin:… https://localhost:9200` | `200`, sans `-k` | ✅ |
| T09 | Dashboards en HTTPS | navigateur → `https://localhost:5601` | Page de connexion (après acceptation de la CA) | ✅ |
| T10 | Lecture seule de l'analyste | 7 appels avec `analyst_soc` | Lecture `200`, écriture / suppression / sécurité / création d'objet `403` | ✅ (`marlyse-analyst-lecture-seule.png`) |
| T11 | Compte Fluent Bit limité | `DELETE` d'un index avec `fluentbit_writer` | `403` | ✅ |
| T12 | Ports exposés | `ss -ltn` | Seul `NGINX_PORT` sur `0.0.0.0` ; 5601, 9200, 8025, 2020, 24224 sur `127.0.0.1` | ✅ (8080 seul ouvert) |
| T13 | Aucun secret dans Git | `git ls-files \| grep -E '\.env$\|\.key$\|\.mmdb$\|\.pem$'` | Aucun résultat | ✅ 0 fichier |

## 3. Collecte

| # | Test | Commande | Attendu | 26/11 |
|---|---|---|---|---|
| T14 | Site cible | `curl http://localhost:8080/health` | `200` | ✅ |
| T15 | Index créés | `_cat/indices/logs-*,metrics-*` | `logs-nginx`, `logs-app`, `logs-system`, `metrics` du jour | ✅ |
| T16 | GeoIP | requêtes avec `X-Forwarded-For` public | `client_geo.location` renseigné | ✅ 3 055 / 3 056, 8 pays |
| T17 | Santé de Fluent Bit | `curl http://127.0.0.1:2020/api/v1/health` | `ok` | ✅ |
| T18 | RAM réelle | dernier document `metrics.mem` | `mem_p` proche de la colonne « utilisé » de `free` | ✅ (77,2 % contre 77,6 %) |

## 4. Détection et alertes

| # | Test | Commande | Attendu | 26/11 |
|---|---|---|---|---|
| T19 | Scénario court | `./scenario.sh --lines 3000 --no-pause --no-latency --no-outage` | 3 000 + 16 + 40 requêtes | ✅ |
| T20 | Alertes reçues | Mailpit `http://localhost:8025` (2 min après) | INFRA-01, SEC-01, SEC-02 | ✅ (SEC-01 : 15 injections sur 15) |
| T21 | Alertes sans erreur | `_plugins/_alerting/monitors/alerts` | État `COMPLETED`, aucun `error_message` | ✅ |
| T22 | Scénario complet | `./scenario.sh` (≈ 20 min, dans un **terminal**) | 5 alertes sur 5, par mail et Discord | ✅ le 25/11 sur le PC du chef (§7) |
| T23 | Tableaux de bord | Vue Exploitation et Vue Direction, « Last 30 minutes » | Aucun panneau en erreur, cartes avec points, CPU/RAM affichés | ✅ le 25/11 |

## 5. Retour à l'état initial

| # | Test | Commande | Attendu | 26/11 |
|---|---|---|---|---|
| T24 | Arrêt sans perte | `docker compose down` puis `up -d` | Mêmes données, `setup` de nouveau `[OK]` | ✅ (65 312 logs conservés) |
| T25 | Remise à zéro | `docker compose down -v` | Volumes supprimés | ✅ (projet de test) |

## 6. Anomalies trouvées par les tests et corrigées

| Anomalie | Trouvée par | Correction |
|---|---|---|
| Le DoS n'envoie que 24 requêtes lancé dans un terminal | Jerry (lancement manuel) | Variable `DOS_LINES` (bash écrasait `LINES`) |
| Discover : « Could not locate that index-pattern-field (@timestamp) » sur `logs-app-*` | Capture de l'Épreuve du feu | Liste des champs ajoutée à l'index pattern |
| Panneau CPU/RAM en erreur | Revue des tableaux de bord | Liste des champs de `metrics-*` |
| RAM affichée à 97 % | Comparaison avec `free` | Champ `mem_p` calculé par Fluent Bit |
| SEC-01 : 13 injections sur 15 | Comptage après l'Épreuve du feu | Motif `1=1` cherché dans `uri.keyword` |

## 7. Points de vigilance pour la campagne n° 2

- `vm.max_map_count ≥ 262144` : sans lui, OpenSearch s'arrête au démarrage (`preflight.sh` le
  corrige avec `sudo`).
- Ports 5601, 8025, 8080 et 9200 libres (sinon changer `NGINX_PORT` dans `.env`).
- Utilisateur différent de 1000:1000 : vérifier que `init.sh` a bien ajouté `HOST_UID` / `HOST_GID`.
- Windows : Docker Desktop + WSL2, et `wsl -d docker-desktop sysctl -w vm.max_map_count=262144`.
- Lancer `scenario.sh` dans un **vrai terminal**, depuis la racine du dépôt.
