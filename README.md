# OpenSearch + Fluent Bit — Moteur de logs & analyse de sécurité

**Projet d'expertise Monitoring & Observabilité — Groupe 5**
IFRI – Université d'Abomey-Calavi · Licence 3 Sécurité Informatique & SI · M. Abousidikou ODJO · 2026-2027

Plateforme de centralisation et d'analyse de logs : **Fluent Bit** collecte, parse et enrichit (GeoIP) les logs
d'une infrastructure web, **OpenSearch** les indexe en texte intégral, **OpenSearch Dashboards** les restitue
(tableaux de bord, recherche forensique) et le plugin **Alerting** notifie les incidents (e-mail Mailpit / webhook).

---

## Déploiement en 3 commandes

```bash
git clone https://github.com/jos06-HUB/OpenSearch-FluentBit-LABO.git && cd OpenSearch-FluentBit-LABO
./scripts/init.sh        # .env avec mots de passe forts aléatoires, certificats, vérification machine
docker compose up -d     # tout démarre et se provisionne seul (GeoIP, templates, tableaux de bord, alertes)
```

`init.sh` ne remplace que les valeurs `A_REMPLACER` et n'écrase jamais un `.env` existant.
Les mots de passe sont dans `.env` (jamais versionné) ; pour recevoir les alertes sur Discord,
y renseigner `DISCORD_WEBHOOK_URL` avant `docker compose up -d`.
Préférer choisir ses mots de passe : `cp .env.example .env`, remplacer les `A_REMPLACER`, puis lancer `./scripts/init.sh`.

Premier démarrage : 2 à 5 min (téléchargement des images, de la base GeoIP, démarrage d'OpenSearch).
Vérifier : `docker compose ps` → services `healthy`, `security-setup` et `setup` terminés (`exited (0)`) ;
bilan du provisioning : `docker compose logs setup` (tout `[OK]`).

| Interface | Adresse | Identifiants |
|---|---|---|
| OpenSearch Dashboards | **https**://localhost:5601 (accepter notre CA une fois) | `admin` / mot de passe défini dans `.env`, ou `analyst_soc` en lecture seule |
| API OpenSearch | https://localhost:9200 (hôte uniquement) | idem, certificat `certs/root-ca.crt` |
| Site cible (Nginx) | http://localhost:8080 (`NGINX_PORT`) | — |
| Mailpit (alertes e-mail) | http://localhost:8025 | — |

Prérequis : Docker + Docker Compose v2, ~4 Go de RAM libres, `vm.max_map_count ≥ 262144`
(vérifié et corrigé par `scripts/preflight.sh`). Guide pas à pas : [docs/INSTALLATION.md](docs/INSTALLATION.md).

---

## Architecture

```
 [scenario.sh] ─HTTP─▶ [nginx] ──▶ [api] ──▶ [db PostgreSQL]          réseaux : dmz / backend (interne)
                         │ logs JSON          │ logs conteneurs
                         ▼                    ▼
                    [fluent-bit]  parsing · GeoIP · TLS            réseau : monitoring
                         ▼
                    [opensearch] ◀── [dashboards]
                         │
                         ├── SMTP ──▶ [mailpit]
                         └── webhook ─▶ Discord
```

| Service | Image | Rôle |
|---|---|---|
| `opensearch` | opensearchproject/opensearch:3.9.0 | Indexation et recherche (heap 1,5 Go), TLS maison |
| `security-setup` | opensearchproject/opensearch:3.9.0 | One-shot : hachage des mots de passe + users/rôles via `securityadmin.sh` |
| `dashboards` | opensearchproject/opensearch-dashboards:3.9.0 | Interface HTTPS, tableaux de bord |
| `setup` | build local (alpine:3.22 + curl, jq) | One-shot : base GeoIP, templates, tableaux de bord, alertes (Monitoring as Code) |
| `fluent-bit` | fluent/fluent-bit:5.1.5 | Collecte, parsing, enrichissement GeoIP |
| `nginx` | nginx:1.30.7-alpine | Cible : serveur web / reverse proxy, logs JSON |
| `api` | build local (python:3.12-slim) | Cible : API Flask (produits, login), logs JSON envoyés à Fluent Bit |
| `db` | postgres:17.12-alpine | Cible : base de données |
| `mailpit` | axllent/mailpit:v1.33.1 | Réception des e-mails d'alerte |

---

## Organisation du dépôt

| Dossier | Contenu | Responsable |
|---|---|---|
| `docker-compose.yml`, `scripts/` | Orchestration, pré-vérification, provisioning | ZANNOU Précieux |
| `opensearch/`, `certs/` | Configuration, sécurité, TLS, comptes et rôles | BOUKARI Marlyse |
| `fluent-bit/`, `templates/` | Pipeline de collecte, parsers, GeoIP, mappings | CHETANGNI Kenneth, TOBOULA Christ |
| `targets/` | Infrastructure cible (Nginx, API, BDD) | CHETANGNI Kenneth, ZANNOU Précieux |
| `dashboards/` | Index patterns, tableaux de bord exportés | MEDJA Jerry, AKIBODE Klervie |
| `alerting/` | Canaux de notification et moniteurs d'alerte | TOBOULA Christ |
| `attacker/`, `scenario.sh` | Épreuve du feu | GANSE Gille-Christ |
| `docs/` | Rapport, captures, slides | Toute l'équipe |

Chaque dossier contient un `README.md` décrivant ce qui y est attendu et la liste des tâches.

## Équipe

| Rôle | Membre |
|---|---|
| Chef d'équipe — Architecte Déploiement & IaC | ZANNOU Précieux |
| Ingénieure Sécurisation & Durcissement | BOUKARI Marlyse |
| Ingénieur Collecte, Ingestion & Sondes · Infrastructure cible & Qualité | CHETANGNI Kenneth (avec TOBOULA Christ sur la collecte, ZANNOU Précieux sur l'infrastructure cible) |
| Spécialiste Métrologie & Dashboards | MEDJA Jerry, AKIBODE Klervie |
| Responsable Alerting & Notifications · appui Collecte | TOBOULA Christ |
| Ingénieur Détection & Scénarios d'attaque | GANSE Gille-Christ |

Répartition détaillée et planning : [docs/repartition-groupe5.pdf](docs/repartition-groupe5.pdf).
Règles de travail sur le dépôt : [docs/CONTRIBUER.md](docs/CONTRIBUER.md).

---

## Avancement

- [x] Socle Docker Compose : OpenSearch + Dashboards + Nginx (logs JSON) + PostgreSQL + Mailpit
- [x] Secrets hors du dépôt (`.env.example`), mot de passe admin fort obligatoire
- [x] Pré-vérification de la machine (`scripts/preflight.sh`)
- [x] Application cible derrière Nginx
- [x] Collecte Fluent Bit → OpenSearch (Nginx, application, système, métriques, GeoIP)
- [x] Certificats TLS maison, HTTPS Dashboards, comptes et rôles dédiés (`opensearch/README.md`)
- [x] Tableaux de bord « Vue Direction » et « Vue Exploitation »
- [x] 5 alertes (3 infrastructure, 2 sécurité) + notifications Mailpit / Discord
- [x] `scenario.sh` — Épreuve du feu (5 phases, 5 alertes sur 5)
- [x] Provisioning automatique (Monitoring as Code) : service `setup`
- [x] Rapport technique (`docs/rapport/rapport-groupe5.pdf`, 20 pages) et slides (`docs/slides/`)
