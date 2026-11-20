# `dashboards/` — Métrologie & Tableaux de bord

**Responsables : MEDJA Jerry** (titulaire) et **AKIBODE Klervie** (appui) · Secours : ZANNOU Précieux
**Objectif :** 2 tableaux de bord professionnels, exportés en code et rechargés automatiquement (Pilier 3 — 4 pts).

Partage proposé : **Jerry** → Vue Exploitation + exports ; **Klervie** → Vue Direction + recherches sauvegardées.

## À livrer
- [x] **J1** — Tableau des indicateurs (pour le rapport) :
  - **RED** (Nginx/API) : *Rate* req/s · *Errors* % 4xx/5xx · *Duration* p50/p95/p99 de `request_time`
  - **USE** (hôtes) : *Utilization* CPU/RAM/disque · *Saturation* · *Errors*
  - **SLO** proposé : 99 % des requêtes en moins de 500 ms, disponibilité ≥ 99,5 %
- [ ] **J1** — Maquette papier/Excalidraw des 2 tableaux de bord
- [ ] **J3** — Index patterns : `logs-nginx-*`, `logs-app-*`, `logs-system-*`, `metrics-*`
- [ ] **J3** — **Vue Direction / Synthèse métier** (Klervie) : disponibilité %, respect du SLO, nb d'incidents sécurité, carte mondiale des visiteurs, gros chiffres vert/orange/rouge
- [ ] **J3** — **Vue Exploitation / Technique** (Jerry) : req/s par service, codes HTTP dans le temps, latence p95, top 10 IP, top URL, top User-Agents, requêtes suspectes, carte des attaquants, CPU/RAM, derniers logs d'erreur
- [ ] **J4** — Recherches sauvegardées pour la démo (ex. `uri:*UNION*SELECT*`, `user_agent:*sqlmap*`)
- [ ] **J4** — Export *Saved Objects* → `saved_objects/*.ndjson` (rechargés par `scripts/setup.sh`)
- [ ] Rapport : **Justification des dashboards** (une capture + une phrase de justification par panneau)

## Terminé quand
Après `docker compose down -v && docker compose up -d`, les 2 tableaux de bord réapparaissent **sans rien refaire à la main**,
et pendant le scénario on voit l'attaque (pic de trafic, erreurs, pays) en moins de 30 secondes.

## Astuce
Lancer du trafic pour avoir des données : `scripts/traffic.sh` (fourni par Gille-Christ dès J1).
