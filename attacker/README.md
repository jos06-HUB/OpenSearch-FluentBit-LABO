# `attacker/` + `scenario.sh` — Détection & Scénarios d'attaque

**Responsable : GANSE Gille-Christ** · Secours : AKIBODE Klervie
**Objectif :** l'Épreuve du feu (Pilier 5 — 3 pts) : une attaque réaliste que l'outil détecte en direct.

## Exigence du sujet (Groupe 5)
`scenario.sh` doit :
1. injecter **30 000 lignes de logs** simulant un **déni de service** et une **injection SQL** ;
2. permettre la recherche instantanée des motifs malveillants dans OpenSearch Dashboards ;
3. déclencher une **alerte automatique sur anomalie de volume** avec notification e-mail/webhook.

## Déjà en place (PR `gille-christ/traffic-et-scenarios`)
- `../scripts/traffic.sh` : trafic **normal** continu, options `--url`, `--rate`, `--duration`,
  `--count`, `--no-geoip`, `--quiet`. Détecte les routes disponibles et affiche un résumé
  des codes HTTP à l'arrêt (Ctrl+C). Identifiants de démonstration surchargeables via
  `TRAFFIC_USER` / `TRAFFIC_PASSWORD`.
- `../scenario.sh` : Épreuve du feu complète — Phase 0 (pré-vérification), Phase 1 (DoS,
  30 000 requêtes réparties sur 10 IP publiques simulées), Phase 2 (SQLi : `OR 1=1`,
  `UNION SELECT`, `SLEEP(5)`, `information_schema`, UA `sqlmap`), Phase 3 (brute-force
  401 sur `/login`, IP unique), Phase 4 (restitution : requêtes et liens Dashboards/Mailpit).
  Options `--lines`, `--parallel`, `--sqli`, `--brute`, `--no-pause`, `--url`, `--quiet`.
- `Dockerfile` (alpine + bash + curl + findutils, utilisateur non-root) et
  `docker-compose.snippet.yml` : le **service `attacker` est à intégrer dans
  `docker-compose.yml` par Précieux** (profil `attack`, réseau `dmz`).
- `EPREUVE_DU_FEU.md` : guide de démonstration minute par minute, requêtes de recherche,
  liste des captures, analyse post-incident et dépannage.
- `record-demo.sh` : enregistrement de secours de la démo (nécessite `ffmpeg`).
- `../docs/rapport/7-epreuve-du-feu.md` : section 7 du rapport (à compléter avec les
  mesures réelles relevées le jour J).

## À livrer
- [x] **J1** — `scripts/traffic.sh` : trafic **normal** en continu (pages, recherches, quelques logins), utilisé par toute l'équipe pour tester
- [ ] **J1** — Se mettre d'accord avec Kenneth sur les routes de l'API (`/login`, `/products?search=`)
  → voir `routes-a-valider.md`, à confirmer dès que l'API est branchée
- [ ] **J3** — `Dockerfile` du conteneur `attacker` (alpine + `curl` + `findutils`) — fait ; **service dans `docker-compose.yml` à intégrer par Précieux** (snippet fourni)
- [x] **J3** — `scenario.sh` v1 (à la racine du dépôt) :
  - [x] Phase 0 : vérification que tout est `healthy`
  - [x] Phase 1 : **DoS** — rafale HTTP → ≥ 30 000 lignes
  - [x] Phase 2 : **injection SQL** — `' OR 1=1--`, `UNION SELECT`, `SLEEP(5)`, `information_schema`, UA `sqlmap`
- [x] **J4** — Phase 3 : **brute-force** sur `/login` (401 en rafale)
- [x] **J4** — En-têtes `X-Forwarded-For` avec des **IP publiques de pays variés** (pour la carte GeoIP)
- [x] **J4** — Affichage clair (couleurs, étapes numérotées, pauses), options `--lines N`, à la fin : liens Dashboards/Mailpit et requête à taper
- [ ] **J6** — Enregistrer la **vidéo de secours** de la démo complète (`record-demo.sh` prêt, `ffmpeg` à installer)
- [ ] Animer l'Épreuve du feu le jour J (minutes 10 → 18)
- [ ] Rapport : **Dossier de l'Épreuve du feu** (section rédigée, chronologie/captures à compléter le jour J)

## Terminé quand
`./scenario.sh` lancé sur une stack fraîche → en moins de 2 minutes : pic visible dans les dashboards,
requêtes SQLi retrouvées par recherche, e-mail d'alerte reçu dans Mailpit.

## Cadre
Toutes les attaques visent **uniquement nos propres conteneurs**, dans le réseau Docker du projet.
