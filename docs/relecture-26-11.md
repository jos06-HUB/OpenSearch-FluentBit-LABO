# Relecture du projet : Groupe 5, OpenSearch + Fluent Bit

**Dates :** 1re relecture le 26/11 (état après les PR #31 et #32) · **2e relecture le 26/11 en fin de journée, sur `main` au commit `9e23ffc` (PR #44)** · Méthode : lecture seule, rien n'est modifié par la relecture.

## Résultat : tout ce qui était faux a été corrigé

| # | Point de la 1re relecture | État | Par |
|---|---|---|---|
| 1 | Alerte INFRA-03 qui cite un panneau « Courbe de latence » inexistant | Corrigé : l'alerte cite maintenant « Latence request_time p50 / p95 / p99 » | PR #42 |
| 2 | Catalogue §6 : « 30 000 requêtes en moins de 30 s », « moins de deux minutes », INFRA-02 « à part » | Corrigé (plus aucune de ces phrases) | PR #36, #42 |
| 3 | Slide 3 de Jerry : « 3 278 chez Précieux » | Corrigé : « 7 656 » (pic du §7) | PR #42 |
| 4 | `attacker/README.md` périmé | Corrigé | PR #42 |
| 5 | README racine : cases « Tableaux de bord » et « scenario.sh » non cochées | Corrigé (cases cochées, 20 pages du PDF mentionnées) | PR #41 |
| 6 | Nginx publié sur toutes les interfaces | Corrigé : `127.0.0.1:${NGINX_PORT:-8080}:80` | PR #44 |
| 7 | DNS périmé dans les conteneurs (alertes Discord muettes) | Documenté dans « Problèmes fréquents » d'`INSTALLATION.md` | PR #42 |
| 8 | Rapport : §1, 2, 4, 8 manquants ; dépassement de pages ; §5.3 trop long | Fait : les 8 sections existent, PDF de **20 pages**, §5.3 allégé | PR #37, #40 |
| 9 | Cases périmées (`fluent-bit`, `scripts`) | Corrigé | PR #41, #42 |

## Vérifications automatiques (2e passe)

- **Aucun secret versionné** (seulement des `A_REMPLACER`), aucun certificat, clé ni base GeoIP suivi.
- **0 fichier invalide** : tous les JSON, NDJSON et YAML se lisent, les scripts bash passent `bash -n`, `docker compose config` passe.
- **0 lien cassé** dans les `.md` (les 3 liens des slides vers les captures sont maintenant valides, la PR #33 est fusionnée).
- **Chiffres cohérents d'un document à l'autre** : 36 950 lignes / 103 554 documents / 82 000 par minute (doublons), 31 416 requêtes (scénario complet), 3 278 et 7 656 (valeur de l'alerte et pic de volume du §7).
- **PDF à jour** : il est postérieur au dernier changement des 8 sections.
- **Seuils cohérents** entre moniteurs, catalogue et dashboards (2 000 par minute, 5 %, 1 s, 5, 20).

## Ce qui reste, et c'est assumé

Ces 4 cases sont décochées dans les README, avec la mention « non réalisé » ou « à faire le jour J » :

- `templates/ism-retention.json` : rétention de 7 jours des index. Non réalisée, citée comme recommandation au §8.4.
- Détecteur Anomaly Detection sur le volume (bonus). Non réalisé, cité au §8.4.
- **Vidéo de secours** de la démo (Gille-Christ, `record-demo.sh` prêt) : **à faire avant la soutenance**, c'est le seul vrai manque.
- Animer l'Épreuve du feu le jour J : à faire le jour J.

Le cluster OpenSearch était en **« yellow »** (4 shards non assignés : les index système du plugin Alerting gardaient 1 réplique sur un seul nœud). Corrigé par la PR #42 : `setup` met les répliques à 0, et le cluster passe au **vert** après `docker compose run --rm setup`.

## Avant la répétition générale et la soutenance

1. `git switch main && git pull`, puis repartir d'un état propre : `docker compose down -v && docker compose up -d`. L'index du jour de la machine de Jerry contient encore des doublons (158 932 documents).
2. `docker compose restart fluent-bit` si l'image ou le réglage a changé, et `docker compose run --rm setup` (recharge les alertes et passe le cluster au vert).
3. Si le réseau a changé depuis le démarrage : `docker compose restart opensearch`, puis attendre « healthy » (alertes Discord).
4. Une seule machine lance `./scenario.sh` (sinon les alertes sont doublées dans le salon).
5. Régler le rafraîchissement des dashboards sur **5 secondes** (il est en pause par défaut).

## Ce qui n'a pas été relu

Le contenu détaillé du guide de durcissement, des §6 et §7 ligne à ligne, et le rendu du PDF page par page. Une installation sur un clone vierge de `main` a en revanche été testée le 26/11 vers midi (commit `0014d39`) : 5 alertes sur 5, 30 357 documents pour 30 357 lignes Nginx.
