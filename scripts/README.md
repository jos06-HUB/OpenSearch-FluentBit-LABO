# `scripts/` — Outillage et provisioning

**Responsable : ZANNOU Précieux** · Secours : MEDJA Jerry

| Script | Rôle | Auteur | Statut |
|---|---|---|---|
| `preflight.sh` | Vérifie Docker, `vm.max_map_count`, RAM, `.env`, ports | Précieux | fait |
| `gen-certs.sh` | Génère la PKI locale (CA + certificats) dans `certs/` | Marlyse | J2 |
| `traffic.sh` | Trafic normal continu | Gille-Christ | J1 |
| `setup.sh` | Provisioning au démarrage : templates, ISM, dashboards, canaux et moniteurs via l'API | Précieux (+ Jerry, Christ) | J4 |

## À livrer (Précieux)
- [x] Socle `docker-compose.yml` : réseaux, volumes, healthchecks, limites mémoire
- [x] `preflight.sh`
- [ ] **J2** — Intégration des services `api` et `fluent-bit`
- [ ] **J4** — Conteneur `setup` (one-shot) exécutant `setup.sh` une fois OpenSearch `healthy`
- [ ] **J5** — README final, test de déploiement en 3 commandes
- [ ] Rapport : Contexte, outil, matrice des responsabilités, schéma d'architecture et flux réseau
