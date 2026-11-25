# 2. Architecture technique, flux réseau et infrastructure cible

**Rédacteurs : ZANNOU Précieux, CHETANGNI Kenneth (infrastructure cible)** · 2 pages

## 2.1 Vue d'ensemble

Toute la plateforme tient dans un seul fichier `docker-compose.yml` : neuf services, trois
réseaux, quatre volumes. Elle se déploie en trois commandes (`git clone`, `./scripts/init.sh`,
`docker compose up -d`) et a été validée sur une installation vierge en **3 min 53**.

```text
                 Internet / poste client
                          │ HTTP :8080 (seul port ouvert à l'extérieur)
  ┌──────── dmz ──────────▼──────────────────────────────────────────────┐
  │                    nginx  (reverse proxy, logs JSON)                  │
  └──────────────────────┬──────────────────────┬────────────────────────┘
  ┌──── backend (interne, sans Internet) ───────▼────────────┐   volume nginx_logs
  │   api (Flask + gunicorn) ───SQL───▶ db (PostgreSQL 17)    │   (lecture seule)
  └────────┬──────────────────────────────────────────────────┘          │
           │ sortie standard → pilote Docker fluentd (127.0.0.1:24224)    │
  ┌──── monitoring ──▼───────────────────────────────────────────────────▼──┐
  │  fluent-bit ──TLS──▶ opensearch ◀──TLS── dashboards ◀── https :5601       │
  │  (parse, GeoIP,      (index,       │                                       │
  │   métriques)          alerting) ───┼──SMTP──▶ mailpit (:8025)              │
  │                                    └──HTTPS─▶ Discord (webhook)            │
  │  one-shot : security-setup (comptes, rôles) · setup (templates, tableaux   │
  │             de bord, alertes, base GeoIP)                                  │
  └───────────────────────────────────────────────────────────────────────────┘
```

| Service | Image (version épinglée) | Rôle | Réseau | Mémoire |
|---|---|---|---|---|
| `opensearch` | opensearch:3.9.0 | Indexation, recherche, alertes | monitoring | heap 1,5 Go, plafond 3 Go |
| `dashboards` | opensearch-dashboards:3.9.0 | Interface HTTPS | monitoring | 1 Go |
| `fluent-bit` | fluent-bit:5.1.5 | Collecte, parsing, GeoIP, métriques | monitoring | 256 Mo |
| `security-setup` | opensearch:3.9.0 | One-shot : charge comptes et rôles (`securityadmin`) | monitoring | — |
| `setup` | build local (alpine 3.22) | One-shot : GeoIP, templates, tableaux de bord, alertes | monitoring | 128 Mo |
| `mailpit` | mailpit:v1.33.1 | Serveur SMTP de réception des alertes | monitoring | — |
| `nginx` | nginx:1.30.7-alpine | Cible : reverse proxy, journal d'accès JSON | dmz + backend | — |
| `api` | build local (python 3.12-slim) | Cible : API Flask (produits, connexion) | backend | 256 Mo |
| `db` | postgres:17.12-alpine | Cible : base de données | backend | — |

Mesure réelle en fonctionnement : **2,8 Gio** pour l'ensemble, dont 2,44 Gio pour OpenSearch,
21 Mo pour Fluent Bit et 44 Mo pour l'API. C'est la fourchette annoncée par l'énoncé
(2,5 à 3 Go) : un PC de 8 Go suffit.

## 2.2 Cloisonnement réseau

| Réseau | Membres | Propriété | Raison |
|---|---|---|---|
| `dmz` | nginx | Seul réseau joignable depuis l'extérieur | Nginx est l'unique point d'entrée |
| `backend` | nginx, api, db | `internal: true` : aucune sortie vers Internet | Une API compromise ne peut ni exfiltrer ni télécharger d'outil |
| `monitoring` | opensearch, dashboards, fluent-bit, mailpit, setup, security-setup | Isolé des cibles | Un attaquant sur la cible n'atteint pas la supervision |

Nginx est le **seul pont** entre l'extérieur et le backend. La supervision ne partage **aucun
réseau** avec les cibles : Fluent Bit lit le journal Nginx dans un volume monté en lecture
seule, et les logs de l'API lui sont remis par le démon Docker, pas par le réseau des cibles.

**Ports publiés sur l'hôte.** Seul Nginx écoute sur toutes les interfaces (`0.0.0.0:8080`,
réglable par `NGINX_PORT`). Dashboards (5601), l'API OpenSearch (9200), Mailpit (8025), la santé
de Fluent Bit (2020) et l'entrée des logs de l'API (24224) sont liés à **127.0.0.1** :
invisibles depuis le réseau local.

## 2.3 Matrice des flux

| # | Source → destination | Protocole / port | Chiffrement | Authentification |
|---|---|---|---|---|
| 1 | Client → nginx | HTTP 80 (publié 8080) | Non (site de démonstration) | — |
| 2 | nginx → api | HTTP 5000 | Non (réseau interne) | — |
| 3 | api → db | PostgreSQL 5432 | Non (réseau interne) | Compte `app_user` (`.env`) |
| 4 | nginx → fluent-bit | Fichier `access.json` (volume `nginx_logs`) | — | Lecture seule |
| 5 | Démon Docker → fluent-bit | Forward 24224 (127.0.0.1) | Non (boucle locale) | — |
| 6 | fluent-bit → opensearch | HTTPS 9200 | **TLS vérifié** (notre CA) | `fluentbit_writer` (écriture seule) |
| 7 | dashboards → opensearch | HTTPS 9200 | **TLS vérifié** | `kibanaserver` |
| 8 | Navigateur → dashboards | HTTPS 5601 (127.0.0.1) | **TLS** (notre CA) | `admin`, `analyst_soc`… |
| 9 | setup → opensearch, dashboards | HTTPS 9200 / 5601 | **TLS vérifié** | `admin` (au démarrage seulement) |
| 10 | opensearch → mailpit | SMTP 1025 | Non (réseau interne) | — |
| 11 | opensearch → Discord | HTTPS 443 | **TLS** | URL secrète du webhook (`.env`) |

Tous les flux qui transportent des logs ou des identifiants vers la supervision sont chiffrés
et vérifiés par notre propre autorité de certification (§3).

## 2.4 Infrastructure cible

**Nginx** sert le site statique et relaie `/products` et `/login` vers l'API (délai de
connexion 5 s, de lecture 15 s). Son journal d'accès est écrit **directement en JSON** (date,
`client_ip`, méthode, URI, statut, octets, `request_time`, `upstream_response_time`,
User-Agent) : chaque champ arrive déjà typé dans OpenSearch, sans expression régulière fragile.
`real_ip` remplace l'adresse du proxy par celle de `X-Forwarded-For`, mais **uniquement** si la
requête vient des réseaux privés de Docker. La sonde `/health` est exclue des statistiques.

**L'API** (Flask 3.1, gunicorn à 2 workers, utilisateur non-root) expose trois routes :
`/health` (état de la base), `/products?search=` (recherche dans le catalogue) et `/login`.
Toutes les requêtes SQL sont **paramétrées** : l'injection SQL de l'Épreuve du feu est
journalisée, mais reste sans effet sur la base. Les mots de passe sont stockés hachés en
bcrypt (`pgcrypto`). L'API écrit un log JSON par requête sur sa sortie standard (route, requête
décodée, statut, durée, événement `login_failed`) ; Docker le transmet à Fluent Bit.

**PostgreSQL 17** contient deux tables (`users`, `products`), créées au premier démarrage par
`init.sql` ; le compte de démonstration `alice` est créé par l'API avec le mot de passe de `.env`.

## 2.5 Démarrage ordonné et provisioning

Les dépendances (`depends_on` avec conditions) imposent un ordre sans intervention humaine :

1. `db` → `api` (*healthy*) → `nginx` (*healthy*) ; en parallèle `opensearch` (*healthy*) ;
2. `security-setup` charge les comptes et les rôles, puis s'arrête ;
3. `dashboards` démarre (*healthy*) ;
4. `setup` télécharge la base GeoIP si elle manque, charge les 4 templates d'index, importe les
   tableaux de bord et les recherches, crée les canaux et les 5 moniteurs, puis s'arrête ;
5. `fluent-bit` ne démarre **que si `setup` a réussi** : il dispose alors de la base GeoIP et
   des bons types de champs dès le premier log.

Le dépôt fait foi : à chaque démarrage, `setup` remet les objets dans l'état versionné. Les
données vivent dans quatre volumes nommés (`opensearch_data`, `db_data`, `nginx_logs`,
`fluentbit_storage`) et survivent à `docker compose down`. Fluent Bit garde sa position de
lecture et un tampon disque : un redémarrage ne perd ni ne duplique aucun log.
