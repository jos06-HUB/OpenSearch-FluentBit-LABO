# OpenSearch + Fluent Bit — Moteur de logs & analyse de sécurité

**Projet d'expertise Monitoring & Observabilité — Groupe 5**
IFRI – Université d'Abomey-Calavi · Licence 3 Sécurité Informatique & SI · M. Abousidikou ODJO · 2026-2027

Plateforme de centralisation et d'analyse de logs : **Fluent Bit** collecte, parse et enrichit (GeoIP) les logs
d'une infrastructure web, **OpenSearch** les indexe en texte intégral, **OpenSearch Dashboards** les restitue
(tableaux de bord, recherche forensique) et le plugin **Alerting** notifie les incidents (e-mail Mailpit / webhook).

---

## Déploiement en 4 commandes

```bash
git clone https://github.com/jos06-HUB/OpenSearch-FluentBit-LABO.git && cd OpenSearch-FluentBit-LABO
cp .env.example .env && nano .env                 # remplacer TOUS les A_REMPLACER (dont les comptes de service)
./scripts/gen-certs.sh && ./scripts/preflight.sh  # CA + certificats maison, puis vérification machine
docker compose up -d
```

Premier démarrage : ~2 min (téléchargement des images puis démarrage d'OpenSearch).
Vérifier : `docker compose ps` → tous les services doivent être `healthy`.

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
 [attacker] ──HTTP──▶ [nginx] ──▶ [api] ──▶ [db PostgreSQL]          réseaux : dmz / backend (interne)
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
| `api` | build local | Cible : application *(J1-J2)* |
| `db` | postgres:17.12-alpine | Cible : base de données |
| `mailpit` | axllent/mailpit:v1.33.1 | Réception des e-mails d'alerte |
| `attacker` | build local | Exécution de `scenario.sh` *(J3)* |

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
- [ ] Tableaux de bord « Vue Direction » et « Vue Exploitation »
- [x] 5 alertes (3 infrastructure, 2 sécurité) + notifications Mailpit / Discord
- [ ] `scenario.sh` — Épreuve du feu
- [x] Provisioning automatique (Monitoring as Code) : service `setup`
- [ ] Rapport technique et présentation
