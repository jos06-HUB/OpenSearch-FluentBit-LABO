# `targets/` — Infrastructure cible & Qualité

**Responsable : CHETANGNI Kenneth** · En binôme avec : **ZANNOU Précieux** · Secours : AKIBODE Klervie

> Partage proposé : Kenneth → API et `init.sql` ; Précieux → intégration dans `docker-compose.yml`, Nginx → API, healthchecks.
> La recette, le test sur PC neuf et la mise en page du rapport restent à Kenneth.
**Objectif :** l'infrastructure supervisée (au moins 2 conteneurs exigés) qui produit des logs réalistes, et la recette finale.

## Déjà en place
- `nginx/` : Nginx avec logs d'accès JSON et route `/health`, page provisoire
- `db/` : PostgreSQL (scripts `.sql` de ce dossier exécutés au premier démarrage)

## À livrer
- [x] **J1** — `api/` : petite API (Flask ou Node) + `Dockerfile`, routes :
  - `GET /health`
  - `POST /login` (401 si mauvais identifiants → nécessaire pour le brute-force)
  - `GET /products?search=...` (requête SQL vers PostgreSQL → cible de l'injection SQL)
  - logs applicatifs en **JSON** sur la sortie standard (niveau, route, utilisateur, durée SQL)
- [x] **J1** — `db/init.sql` : tables `users`, `products` + données de test
- [ ] **J1** — `nginx/nginx.conf` : `proxy_pass` vers l'API, `real_ip_header X-Forwarded-For` (pour que la GeoIP voie des IP publiques)
- [ ] **J1** — Service `api` dans `docker-compose.yml` (réseau `backend`, healthcheck) — à valider avec Précieux
- [ ] **J5** — `docs/recette.md` : checklist de tests (démarrage, logs, dashboards, 4 alertes, mail reçu)
- [ ] **J5** — Test complet sur un **PC qui n'a jamais lancé le projet** : clone → 3 commandes → scénario
- [ ] **J6** — Assemblage et mise en page du rapport (avec relecture de Précieux)
- [ ] Rapport : section **Infrastructure cible** + annexes

## Terminé quand
`curl "http://localhost:8080/products?search=test"` renvoie des produits, et la ligne correspondante apparaît dans `access.json`.

## Routes dont le scénario a besoin
À confirmer avec Gille-Christ avant J3 : `/login`, `/products?search=`, et éventuellement `/admin`.
