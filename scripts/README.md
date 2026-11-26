# `scripts/` — Outillage et provisioning

**Responsable : ZANNOU Précieux** · Secours : MEDJA Jerry

| Script | Rôle | Auteur | Statut |
|---|---|---|---|
| `preflight.sh` | Vérifie Docker, `vm.max_map_count`, RAM, `.env`, ports | Précieux | fait |
| `gen-certs.sh` | Génère la PKI locale (CA + certificats nœud, admin, dashboards) dans `certs/` | Marlyse | fait |
| `setup-security-container.sh` | Hache les mots de passe et applique users/rôles via `securityadmin.sh` (service `security-setup`) | Marlyse | fait |
| `traffic.sh` | Trafic normal continu | Gille-Christ | J1 |
| `setup.sh` + `Dockerfile.setup` | Provisioning au démarrage (service `setup`) : base GeoIP, templates, tableaux de bord, canaux et moniteurs via l'API | Précieux | fait |

## À livrer (Précieux)
- [x] Socle `docker-compose.yml` : réseaux, volumes, healthchecks, limites mémoire
- [x] `preflight.sh`
- [x] `gen-certs.sh` + service `security-setup` (Marlyse) — à lancer avant `docker compose up -d`
- [x] **J2** — Intégration des services `api` et `fluent-bit`
- [x] **J4** — Conteneur `setup` (one-shot) exécutant `setup.sh` après OpenSearch et Dashboards, avant Fluent Bit (testé sur une installation vierge : 1 min 54)
- [x] **J5** — README final, test de déploiement en 3 commandes (`scripts/init.sh`)
- [x] Rapport : Contexte, outil, matrice des responsabilités, schéma d'architecture et flux réseau
