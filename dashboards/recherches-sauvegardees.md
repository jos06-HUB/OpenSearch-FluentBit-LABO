# Recherches sauvegardées — démonstration (J4)

**Rédactrice :** AKIBODE Klervie (Vue Direction, recherches sauvegardées) · **Appui :** MEDJA Jerry (Vue Exploitation)
**Index :** `logs-nginx-*` (Nginx) et `logs-app-*` (API)
**Langage :** Lucene (sélecteur de langage de *Discover*, à gauche de la barre de recherche)

> **État :** le document est prêt ; les recherches seront créées dans Dashboards **dès que
> Fluent Bit alimente `logs-nginx-*`** (J2, Kenneth/Christ). Tant que l'index n'existe pas,
> *Discover* ne peut pas enregistrer de recherche.

## 1. À quoi ça sert

Une recherche sauvegardée n'est **pas** un tableau de bord. C'est une **vue de documents bruts**,
utilisée pendant l'Épreuve du feu pour **prouver la détection** : on montre la ligne de log,
avec l'heure, l'IP, l'URI et le user-agent.

| Tableau de bord (agrégats) | Recherche sauvegardée (documents) |
|---|---|
| répond à « combien ? quelle tendance ? » | répond à « **qui**, **quand**, **avec quoi** ? » |
| vue Direction / Exploitation | preuve forensique, drill-down après alerte |
| rafraîchissement 30 s | on ouvre, on filtre, on cite une ligne |

Chaque recherche est reliée à une alerte du catalogue (`alerting/README.md`) : l'alerte dit
« ça a franchi le seuil », la recherche dit « voilà la requête exacte ».

## 2. Prérequis (à vérifier avant de créer les recherches)

1. Index pattern `logs-nginx-*` créé, champ de temps **`@timestamp`**.
2. Dans *Stack Management → Index Patterns → `logs-nginx-*`*, vérifier que `user_agent` possède
   un sous-champ `.keyword` (créé automatiquement par le mapping dynamique). Sinon, utiliser
   `user_agent:*sqlmap*` sans `.keyword`.
3. Période réglée sur **Last 24 hours** en démonstration, **Last 15 minutes** pendant l'attaque
   (les recherches enregistrent la requête, **pas** la période — c'est un réglage de la barre
   de temps, pas de la recherche).
4. Trier sur `@timestamp` décroissant pour avoir la preuve la plus récente en haut.

## 3. Les 10 recherches

| # | Nom à saisir | Index | Requête | Ce que ça prouve | Moment de la démo | Alerte liée |
|---|---|---|---|---|---|---|
| 1 | `01 - Trafic normal` | logs-nginx-* | `NOT status:[400 TO 599]` | la baseline avant l'attaque, à comparer avec la suite | début | — |
| 2 | `02 - Erreurs 5xx` | logs-nginx-* | `status:[500 TO 599]` | la panne / le pic d'erreurs serveur | Épreuve du feu | INFRA-02 |
| 3 | `03 - SQLi dans l'URI` | logs-nginx-* | `uri:(*UNION* OR *SELECT* OR *1=1* OR *SLEEP* OR *information_schema*)` | l'injection telle qu'elle arrive, dans l'URL | SQLi | SEC-01 |
| 4 | `04 - SQLi côté API` | logs-app-* | `query:(*UNION* OR *SELECT* OR *1=1* OR *SLEEP* OR *information_schema*)` | la même attaque **décodée**, lisible par un humain | SQLi | SEC-01 |
| 5 | `05 - Outil sqlmap` | logs-nginx-* | `user_agent.keyword:*sqlmap*` | l'outil utilisé par l'attaquant | SQLi | SEC-01 |
| 6 | `06 - Brute-force login` | logs-nginx-* | `uri:"/login" AND status:401` | les échecs de connexion en rafale | brute-force | SEC-02 |
| 7 | `07 - Reconnaissance` | logs-nginx-* | `uri:(*.env* OR *.git* OR *wp-login* OR *phpmyadmin* OR *admin*)` | le scan de fichiers sensibles *(peut rester vide : non généré par `scenario.sh`)* | scan | — |
| 8 | `08 - Latence > 1 s` | logs-nginx-* | `request_time:>1` | les requêtes lentes, au-delà du garde-fou *(peut rester vide : non généré par `scenario.sh`)* | latence | INFRA-03 |
| 9 | `09 - IP attaquante` | logs-nginx-* | `client_ip:"185.220.101.5"` | le drill-down : tout ce qu'a fait une source | après l'attaque | SEC-01 / SEC-02 |
| 10 | `10 - 4xx en masse` | logs-nginx-* | `status:[400 TO 499]` | les erreurs client, signal de scan ou de brute-force | scan | SEC-02 |

> Les requêtes 1 à 9 reprennent les indicateurs de `dashboards/indicateurs.md` (§3, lignes 3, 4 et 6)
> et les seuils de `alerting/README.md` : une recherche ne doit jamais contredire une alerte.

## 4. Le jeu de données réel du scénario

Ces valeurs viennent de `scenario.sh` (branche `gille-christ/traffic-et-scenarios`) : les requêtes
ci-dessus sont écrites pour **retomber exactement** sur ce que l'attaque produit.

| Élément | Valeur |
|---|---|
| IP attaquante (SEC-01 / SEC-02) | `185.220.101.5` (envoyée dans `X-Forwarded-For`) |
| User-agent sqlmap | `sqlmap/1.7.11#stable (https://sqlmap.org)` |
| Payloads SQLi | `%27%20OR%201=1--`, `%27%20UNION%20SELECT%20username,password%20FROM%20users--`, `1%27%20AND%20SLEEP(5)--`, `1%20UNION%20SELECT%20table_name%20FROM%20information_schema.tables--` |
| Cible de l'injection | `/products?search=…` |
| Cible du brute-force | `/login` (HTTP 401) |
| IP simulées (DoS + trafic normal) | 10 IP publiques envoyées dans `X-Forwarded-For` (liste exacte dans `scenario.sh` et `scripts/traffic.sh`) |

**Conséquence utile à connaître :** le payload arrive **encodé** (`'` → `%27`, espace → `%20`),
mais les mots-clés `UNION`, `SELECT`, `SLEEP`, `information_schema` et `1=1` restent en clair
dans `uri`. La recherche 3 fonctionne donc telle quelle. Les espaces et les quotes, eux, ne se
retrouvent pas tels quels — c'est pour ça que la recherche 4 (champ `query`, décodé par l'API)
est la preuve la plus lisible.

## 5. Mode opératoire (quand l'index existe)

1. *Discover* → sélectionner l'index pattern (`logs-nginx-*` ou `logs-app-*`).
2. Régler la période, saisir la requête, vérifier que les documents remontent.
3. **Save** (icône disquette) → nom **exactement** celui du tableau (§3) → *Save*.
4. Recommencer pour les 10 recherches (changer d'index pattern pour la n° 4).
5. *Stack Management → Saved Objects* → cocher les 10 recherches **et l'index pattern** →
   *Export* → déposer le fichier dans `dashboards/saved_objects/`.
6. Commit + PR : le fichier NDJSON est rechargé par `scripts/setup.sh`.

**Nommage imposé :** les préfixes `01 -` … `10 -` gardent l'ordre de la démo dans le menu
*Open* et dans l'export. Ne pas les renommer après l'export, sinon le NDJSON et le dépôt divergent.

## 6. Terminé quand

- [ ] Les 10 recherches apparaissent dans *Discover → Open* avec les noms exacts du §3.
- [ ] Chacune remonte **au moins un document** après `scenario.sh`, sauf les recherches 7 (scan) et 8 (latence), que le scénario ne génère pas pour l'instant.
- [ ] `dashboards/saved_objects/*.ndjson` est versionné et contient les 10 recherches.
- [ ] Après un `docker compose down -v` + `scripts/setup.sh`, les recherches sont de retour.

## 7. Ce qu'il faut savoir dire à l'oral

- « Une recherche sauvegardée, c'est la **preuve** derrière l'agrégat : le dashboard dit
  “5 % de 5xx”, la recherche dit “voilà les 40 lignes concernées, à 14:32, depuis cette IP”. »
- « La recherche 3 voit l'attaque **encodée**, la 4 la voit **décodée** côté API : c'est le même
  événement, observé à deux étages du pipeline. C'est l'intérêt d'avoir Fluent Bit entre les deux. »
- « Le brute-force se compte **par IP** : 40 échecs venant de 40 IP différentes, ce n'est pas la
  même chose que 40 échecs venant d'une seule. C'est pour ça que SEC-02 agrège par `client_ip`. »
- « Ces recherches sont **exportées en NDJSON** : elles font partie du provisioning, pas d'un
  clic perdu dans une interface. »

## 8. Pièges à éviter

| Piège | Conséquence | Parade |
|---|---|---|
| Enregistrer la recherche sur `*` (tous les index) | résultats mélangés, champ absent | toujours choisir l'index pattern avant de sauver |
| Utiliser `user_agent:*sqlmap*` sans `.keyword` | erreur ou recherche très coûteuse sur un champ `text` analysé | viser `user_agent.keyword` |
| `uri:*UNION*` ne remonte rien | le champ `uri` est analysé en minuscules ; un joker Lucene n'est **pas** analysé, donc la casse compte | essayer `uri:*union*`, puis `uri.keyword:*UNION*` (mapping à voir avec Kenneth/Christ) |
| Chercher `*OR 1=1*` dans `uri` | l'espace est encodé `%20`, le motif peut rater | garder `*1=1*`, ou passer par `query` (API) |
| Croire que la période est enregistrée | la démo s'ouvre sur une plage vide | régler *Last 24 hours* avant chaque prise de parole |
| Renommer après export | le NDJSON ne correspond plus au dépôt | figer les noms avant l'export |
