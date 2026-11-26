# 6. Catalogue des alertes et protocole d'incident

**Rédacteur : TOBOULA Christ, complété par ZANNOU Précieux** · 2-3 pages · Binôme : Kenneth (collecte) · Secours : Marlyse

## 6.1 Matrice des alertes

Cinq règles couvrent les deux familles exigées (3 infrastructure, 2 sécurité ; l'énoncé en
demande 4). Toutes portent sur l'index `logs-nginx-*`, dont le champ de temps est `@timestamp`.

| ID | Famille | Condition | Seuil | Fenêtre | Fréquence | Sévérité | Anti-bruit |
|---|---|---|---|---|---|---|---|
| INFRA-01 | Infrastructure | `count(*)` (toutes requêtes) | > 2 000 / min | `now-1m` | 1 min | 1 — Critique | throttling 10 min |
| INFRA-02 | Infrastructure | `count(status 5xx) / count(*)` | > 5 % | `now-5m` | 5 min | 2 — Haute | throttling 10 min |
| SEC-01 | Sécurité | `uri` contient `UNION`, `SELECT`, `SLEEP`, `information_schema`, **ou** `uri.keyword` contient `1=1`, **ou** UA `sqlmap` | ≥ 5 occurrences | `now-1m` | 1 min | 1 — Critique | throttling 10 min |
| SEC-02 | Sécurité | `uri:"/login" AND status:401`, **agrégé par `client_ip`** | > 20 / IP | `now-1m` | 1 min | 2 — Haute | throttling 10 min + bucket par IP |
| INFRA-03 | Infrastructure | p95 de `request_time` | > 1 s | `now-5m` | 5 min | 3 — Moyenne | throttling 10 min |

La cinquième alerte, **INFRA-03**, calcule le 95e percentile de `request_time` sur 5 minutes et
notifie Mailpit et Discord quand il dépasse 1 s (sévérité 3). Elle est chargée par `alerting/scripts/setup-alerts.sh` et alignée sur le
panneau « Courbe de latence » de la Vue Exploitation (`dashboards/indicateurs.md`, indicateur 5).

## 6.2 Justification des seuils et de la réduction du bruit

**Pourquoi 2 000 req/min ?** Le trafic normal généré par `traffic.sh` est de 2 req/s, soit
120 req/min. Un facteur ~16 sépare la baseline du seuil : le trafic quotidien ne déclenche
jamais INFRA-01, alors que la rafale de `scenario.sh` le franchit largement : de 3 278 à
7 656 requêtes par minute pendant l'Épreuve du feu, soit 1,6 à 3,8 fois le seuil. Une fenêtre d'une minute limite le délai de détection tout en
lissant les micro-pics liés au rechargement d'une page.

**Pourquoi 5 % de 5xx sur 5 minutes ?** Quelques erreurs 500 isolées sont attendues pendant
le développement de l'API. Une fenêtre de 5 minutes et un ratio (et non un nombre absolu)
permettent de détecter une cascade d'erreurs sans pénaliser un service peu trafiqué.

**Pourquoi un p95 supérieur à 1 s sur 5 minutes ?** La moyenne cache les lenteurs : quelques
requêtes très lentes noyées parmi des milliers de rapides ne la font presque pas bouger. Le 95e
percentile dit « 5 % des clients attendent plus que cette valeur ». Une seconde est le seuil où
un utilisateur perçoit la lenteur ; la fenêtre de 5 minutes évite de réveiller l'astreinte pour
une seule requête lente. Le SLO affiché dans la Vue Direction (500 ms) est volontairement plus
exigeant : c'est un objectif de qualité, pas un seuil d'alerte.

**Pourquoi ≥ 5 motifs SQLi ?** Une seule requête contenant `SELECT` peut être légitime dans
une recherche produit. Le seuil de 5 occurrences en une minute caractérise un scan automatisé.
L'ajout du User-Agent `sqlmap` comme critère alternatif couvre le cas où l'attaquant n'envoie
que quelques requêtes mais avec un outil connu.

**Pourquoi agréger SEC-02 par IP ?** Vingt échecs de login répartis sur vingt utilisateurs
sont une charge normale ; vingt échecs depuis **une seule** IP sont un brute-force. Le monitor
utilise donc une aggregation `terms` sur `client_ip` et ne teste que le bucket le plus
rempli. C'est la mesure la plus efficace contre les faux positifs.

**Anti-bruit global.** OpenSearch Alerting n'a pas de clause `for:` comme Prometheus : la
persistance est obtenue par la combinaison (fenêtre de recherche de la requête, fréquence du
moniteur, `throttle_enabled` à 10 minutes sur chaque action). Le throttling évite d'envoyer
une notification par minute pendant toute la durée d'une attaque : l'analyste reçoit un
message au début, puis un rappel 10 minutes plus tard si l'incident dure.

## 6.3 Implémentation « Monitoring as Code »

| Fichier | Rôle |
|---|---|
| `alerting/channels/email-account-mailpit.json` | Compte SMTP `mailpit:1025` (aucun secret) |
| `alerting/channels/email-channel-mailpit.json` | Canal e-mail vers `ALERT_EMAIL_TO` |
| `alerting/channels/webhook-channel-discord.json` | Canal webhook, URL `${DISCORD_WEBHOOK_URL}` injectée à l'exécution |
| `alerting/monitors/*.json` | Les 5 moniteurs (requêtes, conditions Painless, actions, throttling) |
| `scripts/setup.sh` (service `setup`) | Rejoue `setup-alerts.sh` à chaque `docker compose up -d` : les moniteurs ne dépendent jamais d'un clic |
| `alerting/scripts/setup-alerts.sh` | Charge ou met à jour les configs et moniteurs via l'API |
| `alerting/scripts/test-webhook.sh` | Envoie un message de test au salon Discord |

Aucune URL de webhook, aucun mot de passe et aucune adresse e-mail réelle ne sont versionnés :
les valeurs viennent de `.env` (non suivi par Git). `setup-alerts.sh` utilise `jq` pour
substituer les placeholders juste avant l'appel à l'API ; il n'affiche jamais les valeurs.

## 6.4 Protocole d'incident

1. **Réception.** Une notification arrive dans Mailpit (`http://localhost:8025`) et sur le
   salon Discord. Elle porte l'ID de l'alerte, la sévérité, la valeur mesurée et le seuil.
2. **Qualification (≤ 2 min).** Ouvrir la recherche sauvegardée correspondante dans
   `dashboards/recherches-sauvegardees.md` : `03 - SQLi`, `06 - Brute-force login`,
   `02 - Erreurs 5xx`. Identifier l'IP, l'URI, le User-Agent et l'heure du premier événement.
3. **Confirmation.** Vérifier que le pic n'est pas lié à une opération légitime (déploiement,
   test de charge de l'équipe). Le trafic normal `traffic.sh` doit rester sous le seuil.
4. **Containment.** Bloquer l'IP source (ex. `185.220.101.5`), limiter le débit sur `/login`,
   puis lever le throttling si de nouvelles vagues arrivent.
5. **Rétablissement.** Confirmer la baisse du volume dans le dashboard « Vue Exploitation »
   et l'absence de nouvelle notification après 10 minutes.
6. **Post-mortem.** Renseigner la chronologie dans `docs/rapport/7-epreuve-du-feu.md`,
   conserver les captures `gille-04` et `gille-05`, et ajuster le seuil si un faux positif
   s'est produit.

## 6.5 Résultats mesurés pendant l'Épreuve du feu (25/11)

| Alerte | Attaque | Reçue à | Délai | Valeur dans le message | Notifications |
|---|---|---|---|---|---|
| INFRA-01 | DoS (début 22:53) | 22:54:35 | < 1 min | 3 278 req/min (seuil 2 000) | 1 mail + 1 Discord |
| SEC-01 | SQLi (22:58:40) | 22:59:35 | 55 s | 13 requêtes en 1 min (seuil 5) | 1 + 1 |
| SEC-02 | Brute-force (22:59:12) | 22:59:35 | 23 s | 40 échecs, 185.220.101.5 (seuil 20) | 1 + 1 |
| INFRA-03 | Site lent (22:59 → 23:05) | 23:06:46 | passage suivant | p95 = 12,0 s sur 690 requêtes (seuil 1 s) | 1 + 1 |
| INFRA-02 | Panne de l'API (23:08) | 23:09:35 | ~1 min | 300 erreurs sur 486 requêtes, 62 % (seuil 5 %) | 1 + 1 |

**Cinq alertes sur cinq, chacune envoyée une seule fois** par canal, alors que les conditions
sont restées vraies plusieurs minutes : c'est l'effet mesuré du throttling. Aucune alerte n'a
sonné en dehors de l'attaque qui la concerne : le DoS n'a pas déclenché SEC-01, le site lent
n'a pas déclenché INFRA-02 (les 815 requêtes abandonnées sont des 499, pas des 5xx), la panne
n'a pas déclenché SEC-02. Captures : `christ-mailpit-5-alertes.png`, `gille-05-alerte-discord.png`,
`christ-moniteurs.png` (cinq moniteurs actifs, aucune erreur d'exécution).

**Validation sur une installation neuve (26/11).** Après `git clone`, `./scripts/init.sh` et
`docker compose up -d`, sans Discord configuré : INFRA-01, SEC-01 et SEC-02 ont été reçues par
e-mail, et les alertes sont restées à l'état `COMPLETED`. L'absence d'un canal n'empêche donc
pas l'autre de fonctionner.

## 6.6 Limites et points à surveiller

- **Motif `1=1` corrigé après l'Épreuve du feu.** Le champ texte `uri` découpe `1=1` en deux
  mots : `*1=1*` ne trouvait rien. SEC-01 n'a compté que **13 injections sur 15** (les deux
  `admin' OR 1=1 LIMIT 1`, envoyées sans l'outil `sqlmap`, lui échappaient). Le motif est
  désormais cherché dans `uri.keyword` : **15 sur 15** sur l'installation neuve. La même
  correction s'applique aux panneaux et à la recherche 03, pour que tableau de bord et alerte
  donnent le même chiffre.
- **Messages harmonisés après l'Épreuve du feu.** Le message Discord d'INFRA-02 ne donnait aucun
  chiffre, et la latence d'INFRA-03 s'affichait sans arrondi (« 12.001999855041504 s ») : le
  langage des messages (Mustache) ne sait pas calculer. L'arrondi est donc demandé à OpenSearch
  (paramètre `format: "0.00"` du percentile, lu dans `value_as_string`) : « 12.00 s » ; et le
  message Discord d'INFRA-02 reprend les chiffres du mail (« 300 erreurs 5xx sur 489 requêtes »).
- Les alertes dépendent du typage des champs par Fluent Bit (`status` en **integer**,
  `uri.keyword`, `client_ip` en **ip**). Un champ mal typé rend la requête silencieuse.
- L'IP attaquante est simulée dans `X-Forwarded-For`. Nginx applique `real_ip` (proxys de
  confiance limités aux réseaux privés Docker) : `client_ip`, agrégé par SEC-02, contient donc
  l'IP publique simulée, ce qui a été vérifié dans les logs Nginx et API.
- Le salon `#alertes` est opérationnel : `DISCORD_WEBHOOK_URL`, défini uniquement dans `.env`
  (jamais versionné), active le second canal en plus de Mailpit.
