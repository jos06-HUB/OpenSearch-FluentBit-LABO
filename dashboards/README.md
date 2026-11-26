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
- [x] **J3** — Index patterns : `logs-nginx-*`, `logs-app-*`, `logs-system-*`, `metrics-*`
- [x] **J3** — **Vue Direction / Synthèse métier** (Klervie) : 6 panneaux (disponibilité, respect du SLO, requêtes malveillantes détectées, requêtes reçues, activité dans le temps, origine des visiteurs), exportés dans `saved_objects/vue-direction.ndjson`. La carte des visiteurs est en place (GeoIP, `client_geo.location`).
- [x] **J4** — **Vue Exploitation v2** (Jerry) : 11 panneaux (requêtes par minute, latence `request_time` p50/p95/p99 avec seuil à 1 s, codes HTTP, top 10 IP, top 10 URL en erreur, top User-Agents, requêtes suspectes, CPU et RAM de l'hôte, carte des sources suspectes, top 10 pays, derniers logs d'erreur), exportés dans `saved_objects/vue-exploitation.ndjson`. Index patterns `metrics-*` et `logs-system-*` dans `saved_objects/index-patterns.ndjson`
- [x] **J4** — Recherches sauvegardées pour la démo : 10 sur 10 créées et exportées dans `saved_objects/recherches-sauvegardees.ndjson` (la n° 4 utilise l'index pattern `logs-app-*`)
- [x] **J4** — Export *Saved Objects* → `saved_objects/*.ndjson`, rechargés par le service `setup` (PR #25) à chaque `docker compose up -d`. Exporter ses modifications en NDJSON **avant** chaque `up`, sinon `setup` les écrase
- [x] Rapport : **Justification des dashboards**, partie Vue Exploitation (§5.3) : panneau par panneau, lisibilité vérifiée, captures de l'Épreuve du feu complète (`docs/captures/jerry-exploitation-*.png`)
- [ ] Rapport : Vue Direction (§5.4, Klervie) : capture à refaire avec une Épreuve du feu complète, Fluent Bit corrigé

## Terminé quand
Après `docker compose down -v && docker compose up -d`, les 2 tableaux de bord réapparaissent **sans rien refaire à la main**,
et pendant le scénario on voit l'attaque (pic de trafic, erreurs, pays) en moins de 30 secondes.

## Astuce
Lancer du trafic pour avoir des données : `scripts/traffic.sh` (fourni par Gille-Christ dès J1).
