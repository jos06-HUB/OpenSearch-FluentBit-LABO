# `dashboards/` — Métrologie & Tableaux de bord

**Responsables : MEDJA Jerry** (titulaire) et **AKIBODE Klervie** (appui) · Secours : ZANNOU Précieux
**Objectif :** 2 tableaux de bord professionnels, exportés en code et rechargés automatiquement (Pilier 3 — 4 pts).

Partage proposé : **Jerry** → Vue Exploitation + exports ; **Klervie** → Vue Direction + recherches sauvegardées.

## À livrer
- [x] **J1** — Tableau des indicateurs (pour le rapport) :
  - **RED** (Nginx/API) : *Rate* req/s · *Errors* % 4xx/5xx · *Duration* p50/p95/p99 de `request_time`
  - **USE** (hôtes) : *Utilization* CPU/RAM/disque · *Saturation* · *Errors*
  - **SLO** proposé : 99 % des requêtes en moins de 500 ms, disponibilité ≥ 99,5 %
- [x] **J1** — Maquette papier/Excalidraw des 2 tableaux de bord
- [x] **J2** — Premier index pattern `logs-nginx-*` (champ de temps `@timestamp`) sur l'index réel `logs-nginx-2026.11.23`, et premier panneau de la Vue Exploitation : « Codes HTTP dans le temps » (`count(*)` par `status`, histogramme de dates sur `@timestamp`). Objets exportés dans `saved_objects/vue-exploitation.ndjson`
- [ ] **J3** — Index patterns : `logs-nginx-*` et `logs-app-*` **faits**, restent `logs-system-*`, `metrics-*`
- [x] **J3** — **Vue Direction / Synthèse métier** (Klervie) : 5 panneaux (disponibilité, respect du SLO, requêtes malveillantes détectées, requêtes reçues, activité dans le temps), exportés dans `saved_objects/vue-direction.ndjson`. **La carte mondiale des visiteurs reste à ajouter** dès que le filtre GeoIP alimente `client_geo.location`
- [ ] **J3** — **Vue Exploitation / Technique** (Jerry) : **8 panneaux faits** (requêtes par minute, latence p50/p95/p99, codes HTTP, top 10 IP, top 10 URL en erreur, top User-Agents, requêtes suspectes, derniers logs d'erreur), exportés dans `saved_objects/vue-exploitation.ndjson`. **Restent** : la carte des attaquants (GeoIP, Christ) et CPU/RAM (`metrics-*`, Kenneth)
- [x] **J4** — Recherches sauvegardées pour la démo : 10 sur 10 créées et exportées dans `saved_objects/recherches-sauvegardees.ndjson` (la n° 4 utilise l'index pattern `logs-app-*`)
- [ ] **J4** — Export *Saved Objects* → `saved_objects/*.ndjson` (rechargés par `scripts/setup.sh`) : l'export J2 existe déjà (`saved_objects/vue-exploitation.ndjson`, 3 objets avec références), rechargées automatiquement par le service `setup` (`scripts/setup.sh`) à chaque `docker compose up -d`
- [ ] Rapport : **Justification des dashboards** (une capture + une phrase de justification par panneau) : la partie Vue Exploitation est rédigée dans `docs/rapport/5-justification-dashboards.md`, la Vue Direction est rédigée au §5.4 (la case reste non cochée tant que la carte GeoIP manque)

## Terminé quand
Après `docker compose down -v && docker compose up -d`, les 2 tableaux de bord réapparaissent **sans rien refaire à la main**,
et pendant le scénario on voit l'attaque (pic de trafic, erreurs, pays) en moins de 30 secondes.

## Astuce
Lancer du trafic pour avoir des données : `scripts/traffic.sh` (fourni par Gille-Christ dès J1).
