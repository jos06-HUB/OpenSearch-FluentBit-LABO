# 6. Catalogue des alertes et protocole d'incident

**Rédacteur : TOBOULA Christ** · 2-3 pages · Binôme : Kenneth (collecte) · Secours : Marlyse

## 6.1 Matrice des alertes

Quatre règles couvrent les deux familles exigées (2 infrastructure, 2 sécurité). Toutes
portent sur l'index `logs-nginx-*`, dont le champ de temps est `@timestamp`.

| ID | Famille | Condition | Seuil | Fenêtre | Fréquence | Sévérité | Anti-bruit |
|---|---|---|---|---|---|---|---|
| INFRA-01 | Infrastructure | `count(*)` (toutes requêtes) | > 2 000 / min | `now-1m` | 1 min | 1 — Critique | throttling 10 min |
| INFRA-02 | Infrastructure | `count(status 5xx) / count(*)` | > 5 % | `now-5m` | 5 min | 2 — Haute | throttling 10 min |
| SEC-01 | Sécurité | `uri` contient `UNION`, `SELECT`, `1=1`, `SLEEP`, `information_schema` **ou** UA `sqlmap` | ≥ 5 occurrences | `now-1m` | 1 min | 1 — Critique | throttling 10 min |
| SEC-02 | Sécurité | `uri:"/login" AND status:401`, **agrégé par `client_ip`** | > 20 / IP | `now-1m` | 1 min | 2 — Haute | throttling 10 min + bucket par IP |
| INFRA-03 (bonus) | Infrastructure | p95 de `request_time` | > 1 s | `now-5m` | 5 min | 3 — Moyenne | throttling 10 min |

L'alerte bonus **INFRA-03** est activée : `alerting/monitors/INFRA-03-latence.json` calcule le
95e percentile de `request_time` sur 5 minutes et notifie Mailpit et Discord quand il dépasse
1 s (sévérité 3). Elle est chargée par `alerting/scripts/setup-alerts.sh` et alignée sur le
panneau « Courbe de latence » de la Vue Exploitation (`dashboards/indicateurs.md`, indicateur 5).

## 6.2 Justification des seuils et de la réduction du bruit

**Pourquoi 2 000 req/min ?** Le trafic normal généré par `traffic.sh` est de 2 req/s, soit
120 req/min. Un facteur ~16 sépare la baseline du seuil : le trafic quotidien ne déclenche
jamais INFRA-01, alors que la rafale de `scenario.sh` (30 000 requêtes en moins de 30 s)
le franchit largement. Une fenêtre d'une minute limite le délai de détection tout en
lissant les micro-pics liés au rechargement d'une page.

**Pourquoi 5 % de 5xx sur 5 minutes ?** Quelques erreurs 500 isolées sont attendues pendant
le développement de l'API. Une fenêtre de 5 minutes et un ratio (et non un nombre absolu)
permettent de détecter une cascade d'erreurs sans pénaliser un service peu trafiqué.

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
| `alerting/monitors/*.json` | Les 4 moniteurs (requêtes Painless + actions + throttling) |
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

## 6.5 Démonstration pendant l'Épreuve du feu

`scenario.sh` (Gille-Christ) exerce les trois alertes critiques en moins de deux minutes :
le pic de 30 000 requêtes déclenche INFRA-01, les payloads SQLi déclenchent SEC-01 et les
40 statuts 401 depuis `185.220.101.5` déclenchent SEC-02. La démonstration se termine par
l'ouverture de Mailpit et du salon Discord : l'alerte n'est pas seulement configurée, elle
est **reçue**. INFRA-02 est validée à part en envoyant quelques erreurs 500, ou en montrant
le moniteur dans l'interface si le scénario ne génère pas assez de 5xx.

## 6.6 Limites et points à surveiller

- Les alertes dépendent du typage des champs par Fluent Bit (`status` en **integer**,
  `uri.keyword`, `client_ip` en **ip**). Un champ mal typé rend la requête silencieuse.
- L'IP attaquante est simulée dans `X-Forwarded-For`. Nginx applique `real_ip` (proxys de
  confiance limités aux réseaux privés Docker) : `client_ip`, agrégé par SEC-02, contient donc
  l'IP publique simulée, ce qui a été vérifié dans les logs Nginx et API.
- `real_ip` étant actif, le filtre GeoIP doit lire `client_ip` (bascule de `geoip.yaml` prévue en J3).
- Le salon `#alertes` est opérationnel : `DISCORD_WEBHOOK_URL`, défini uniquement dans `.env`
  (jamais versionné), active le second canal en plus de Mailpit.
