# `attacker/` + `scenario.sh` — Détection & Scénarios d'attaque

**Responsable : GANSE Gille-Christ** · Secours : AKIBODE Klervie
**Objectif :** l'Épreuve du feu (Pilier 5 — 3 pts) : une attaque réaliste que l'outil détecte en direct.

## Exigence du sujet (Groupe 5)
`scenario.sh` doit :
1. injecter **30 000 lignes de logs** simulant un **déni de service** et une **injection SQL** ;
2. permettre la recherche instantanée des motifs malveillants dans OpenSearch Dashboards ;
3. déclencher une **alerte automatique sur anomalie de volume** avec notification e-mail/webhook.

## À livrer
- [ ] **J1** — `scripts/traffic.sh` : trafic **normal** en continu (pages, recherches, quelques logins), utilisé par toute l'équipe pour tester
- [ ] **J1** — Se mettre d'accord avec Kenneth sur les routes de l'API (`/login`, `/products?search=`)
- [ ] **J3** — `Dockerfile` du conteneur `attacker` (alpine + `curl` + `hey` ou `ab`) et service dans `docker-compose.yml` (réseau `dmz`)
- [ ] **J3** — `scenario.sh` v1 (à la racine du dépôt) :
  - Phase 0 : vérification que tout est `healthy`
  - Phase 1 : **DoS** — rafale HTTP → ≥ 30 000 lignes
  - Phase 2 : **injection SQL** — `' OR 1=1--`, `UNION SELECT`, `SLEEP(5)`, `information_schema`, UA `sqlmap`
- [ ] **J4** — Phase 3 : **brute-force** sur `/login` (401 en rafale)
- [ ] **J4** — En-têtes `X-Forwarded-For` avec des **IP publiques de pays variés** (pour la carte GeoIP)
- [ ] **J4** — Affichage clair (couleurs, étapes numérotées, pauses), options `--lines N`, à la fin : liens Dashboards/Mailpit et requête à taper
- [ ] **J6** — Enregistrer la **vidéo de secours** de la démo complète
- [ ] Animer l'Épreuve du feu le jour J (minutes 10 → 18)
- [ ] Rapport : **Dossier de l'Épreuve du feu** (chronologie, captures des preuves, analyse post-incident)

## Terminé quand
`./scenario.sh` lancé sur une stack fraîche → en moins de 2 minutes : pic visible dans les dashboards,
requêtes SQLi retrouvées par recherche, e-mail d'alerte reçu dans Mailpit.

## Cadre
Toutes les attaques visent **uniquement nos propres conteneurs**, dans le réseau Docker du projet.
