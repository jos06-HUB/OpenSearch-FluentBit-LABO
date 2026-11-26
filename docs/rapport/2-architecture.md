# 2. Architecture technique, flux réseau et infrastructure cible

**Rédacteurs : ZANNOU Précieux, CHETANGNI Kenneth (infrastructure cible)** · 2 pages

## 2.1 Vue d'ensemble

Toute la plateforme tient dans un seul fichier `docker-compose.yml` : neuf services, trois
réseaux, quatre volumes. Elle se déploie en trois commandes (`git clone`, `./scripts/init.sh`,
`docker compose up -d`) et a été validée sur une installation vierge en **3 min 53**.

```text
                 Internet / poste client
                          │ HTTP 127.0.0.1:8080 (seul point d'entrée)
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

Nginx est le **seul pont** entre l'extérieur et le backend, et la supervision ne partage **aucun
réseau** avec les cibles : Fluent Bit lit le journal Nginx dans un volume en lecture seule, et les
logs de l'API lui sont remis par le démon Docker. **Tous les ports publiés** (Nginx `8080`,
Dashboards, OpenSearch, Mailpit, Fluent Bit) sont liés à **127.0.0.1** : rien n'est joignable depuis
le réseau local. Pour exposer le site à d'autres machines, il suffirait de retirer `127.0.0.1:`
devant le port de Nginx.

## 2.3 Matrice des flux

| # | Source → destination | Protocole / port | Chiffrement | Authentification |
|---|---|---|---|---|
| 1 | Client → nginx | HTTP 80 (publié sur 127.0.0.1:8080) | Non (site de démonstration) | — |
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

**Nginx** sert le site statique et relaie `/products` et `/login` vers l'API (délais de connexion
5 s et de lecture 15 s). Son journal d'accès est écrit **directement en JSON** : chaque champ
(`client_ip`, URI, statut, `request_time`, User-Agent…) arrive typé, sans expression régulière
fragile. `real_ip` reprend l'adresse de `X-Forwarded-For`, **uniquement** pour les requêtes venues
des réseaux privés de Docker. **L'API** (Flask 3.1, gunicorn, utilisateur non-root) expose
`/health`, `/products?search=` et `/login` ; ses requêtes SQL sont **paramétrées** (l'injection de
l'Épreuve du feu est journalisée mais sans effet) et les mots de passe hachés en bcrypt. Elle écrit
un log JSON par requête, que Docker transmet à Fluent Bit. **PostgreSQL 17** contient les tables
`users` et `products`, créées par `init.sql`.

## 2.5 Démarrage ordonné et provisioning

Les conditions `depends_on` imposent l'ordre sans intervention humaine : `db`, `api` puis `nginx`
(*healthy*) ; en parallèle `opensearch`, puis `security-setup` (comptes et rôles) et `dashboards` ;
ensuite `setup` (base GeoIP, 4 templates d'index, tableaux de bord, recherches, canaux et 5
moniteurs) ; enfin `fluent-bit`, qui ne démarre **que si `setup` a réussi** et dispose donc des bons
types de champs dès le premier log. Le dépôt fait foi : à chaque démarrage, `setup` remet les objets
dans l'état versionné. Les données vivent dans quatre volumes nommés et survivent à
`docker compose down` ; Fluent Bit y garde sa position de lecture et un tampon disque, si bien qu'un
redémarrage ne perd aucun log.
