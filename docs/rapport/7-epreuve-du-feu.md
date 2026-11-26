# 7. Dossier de l'Épreuve du feu

**Rédacteurs : GANSE Gille-Christ, complété par ZANNOU Précieux** · 3 pages · Soutenance : créneau 10:00 → 18:00

> Chiffres et captures issus de l'Épreuve du feu complète du **25 novembre 2026, de 22 h 53 à
> 23 h 18** (heure locale), sur le PC du chef d'équipe, stack lancée par `docker compose up -d`.

## 7.1 Objectif et périmètre

Le cahier des charges (Pilier 5, 3 points) exige la démonstration en direct d'une attaque
réaliste, de la détection de l'anomalie par OpenSearch, du déclenchement de l'alerte et de
la remise à l'analyste des éléments nécessaires à la réaction.

Le scénario retenu est un **incident en cinq temps**, exécuté par `scenario.sh` contre notre
propre infrastructure (Nginx → API → PostgreSQL), une famille d'événements par alerte du
catalogue (§6) :

1. un **déni de service** par saturation de requêtes (30 000 lignes de log) ;
2. une **injection SQL** sur le paramètre `search` de `/products` ;
3. un **brute-force** sur `/login` produisant des statuts 401 ;
4. un **site lent** : le CPU de l'API est limité à 5 % pendant 6 minutes ;
5. une **panne de l'API** : le conteneur est arrêté 60 secondes, Nginx renvoie des 5xx.

Aucune cible externe n'est sollicitée. Les adresses placées dans l'en-tête
`X-Forwarded-For` sont des IP publiques géolocalisables ; elles servent uniquement à rendre
la carte GeoIP significative. Les phases 4 et 5 sont **réversibles** : le script rend le CPU
et redémarre l'API à la fin, même après un Ctrl+C.

## 7.2 Chaîne de détection mise en œuvre

```text
scenario.sh ──HTTP──▶ nginx (logs JSON) ──▶ Fluent Bit (parse, GeoIP) ──▶ OpenSearch
                                                                            │
          Dashboards (Discover, Vue Exploitation, Vue Direction) ◀─────────┤
                                                                            │
     moniteurs : INFRA-01 volume · INFRA-02 5xx · INFRA-03 latence p95       │
                 SEC-01 SQLi · SEC-02 brute-force  ◀────────────────────────┘
                                   │
                                   ▼
                     Mailpit (e-mail) + webhook Discord (#alertes)
```

Le scénario **exerce les cinq alertes du catalogue** (3 infrastructure, 2 sécurité) sans
modifier la configuration de la stack : la preuve est reproductible sur une installation
neuve, puisque le service `setup` recharge moniteurs et tableaux de bord à chaque démarrage.

## 7.3 Scénario technique

| Phase | Technique | Volume | Effet observable | Alerte |
|---|---|---|---|---|
| 0 | Pré-vérification | `GET /health` | Cible joignable, conteneurs `healthy` | — |
| 1 | DoS : rafale `curl` parallèle (`xargs -P 16`), 10 IP sources | 30 000 requêtes | Pic de débit, 30 000 lignes dans `access.json` | INFRA-01 |
| 2 | SQLi : `' OR 1=1--`, `UNION SELECT`, `SLEEP(5)`, `information_schema`, UA `sqlmap` | 15 + 1 requêtes | Motifs recherchables dans `logs-app-*` (champ `query` décodé) | SEC-01 |
| 3 | Brute-force : 40 mots de passe, IP unique `185.220.101.5`, UA `hydra` | 40 × 401 | Agrégation par IP > 20 sur 1 min | SEC-02 |
| 4 | Site lent : `docker update --cpus 0.05` sur l'API, 3 req/s sur `/products` | 360 s | p95 de `request_time` > 1 s | INFRA-03 |
| 5 | Panne : `docker stop g5-api`, 5 req/s | 60 s | 502 / 504 renvoyés par Nginx | INFRA-02 |
| 6 | Restitution | — | Discover, tableaux de bord, Mailpit, Discord | — |

Les phases 4 et 5 sont placées **après** le DoS : leurs fenêtres de 5 minutes ne contiennent
plus les 30 000 requêtes de la phase 1, qui sinon noieraient les requêtes lentes et les 5xx
sous les seuils.

## 7.4 Déroulé et chronologie (25/11, heure locale)

| Heure | Événement | Observation | Capture |
|---|---|---|---|
| 22:53 | Phase 1 — DoS | 30 000 requêtes, 100 % de 200, en ~5 min (pic : 7 656 req/min) | gille-06a, gille-01 |
| **22:54:35** | **INFRA-01 reçue** (mail + Discord) | « 3 278 requêtes en 1 minute (seuil 2 000) » — **< 1 min** après le début | christ-mailpit, gille-05 |
| 22:58:40 | Phase 2 — SQLi | 15 charges depuis 10 IP, 1 requête « espace littéral » refusée (400) | gille-02, gille-06b |
| 22:59:12 | Phase 3 — Brute-force | 40 × 401 depuis 185.220.101.5 en une minute | gille-03, gille-06c |
| **22:59:35** | **SEC-01 reçue** | « 13 requêtes SQLi en 1 minute (seuil 5) » — 55 s après l'attaque | christ-mailpit |
| **22:59:35** | **SEC-02 reçue** | « 40 échecs 401 en 1 min depuis 185.220.101.5 (seuil 20) » — 23 s après | christ-mailpit |
| 22:59 → 23:05 | Phase 4 — Site lent | 1 074 requêtes : 259 × 200, **815 × 499** (abandon client à 12 s), 0 × 504 | gille-06d, jerry-latence-seuil |
| **23:06:46** | **INFRA-03 reçue** | « p95 = 12,002 s sur 5 min (seuil 1 s), sur 690 requêtes » | christ-mailpit |
| 23:08 → 23:09 | Phase 5 — Panne de l'API | 300 requêtes, 300 × 5xx (260 × 502, 40 × 504) ; API redémarrée `healthy` | gille-07 |
| **23:09:35** | **INFRA-02 reçue** | « 300 erreurs 5xx sur 486 requêtes (seuil 5 %) », soit 62 % | gille-04 |
| 23:18 | Restitution | Vue Direction : disponibilité 99,1 %, SLO 95,9 %, 53 requêtes malveillantes | klervie-vue-direction-v2 |

**Bilan : cinq alertes sur cinq, chacune reçue une seule fois, par e-mail et sur Discord.**
Les trois alertes à fenêtre d'une minute arrivent en moins d'une minute ; INFRA-03 et
INFRA-02, évaluées toutes les cinq minutes, arrivent au passage suivant du moniteur.

## 7.5 Preuves de détection

Toutes les captures sont dans `docs/captures/`.

| Preuve | Fichier | Ce qu'elle démontre |
|---|---|---|
| Pic de volume | `gille-01-volume.png` | Deux rafales de 30 000 requêtes (répétition de midi et démonstration du soir) au-dessus d'un trafic quasi nul |
| Recherche SQLi | `gille-02-sqli.png` | Les 15 charges retrouvées en une requête, avec l'IP source et la requête décodée |
| Brute-force | `gille-03-bruteforce.png` | 40 statuts 401, une seule IP, une seule minute |
| E-mail d'alerte | `gille-04-alerte-mail.png` | Notification INFRA-02 reçue dans Mailpit, avec ses chiffres |
| Webhook | `gille-05-alerte-discord.png` | Les cinq notifications reçues dans le salon `#alertes` |
| Console | `gille-06-scenario-terminal.png` (+ `06a` à `06d`) | Compteurs de chaque phase, CPU restauré, API redémarrée |
| Panne | `gille-07-panne-5xx.png` | Codes 499 (site lent) puis 502 / 504 (panne) dans le temps |
| Boîte d'alertes | `christ-mailpit-5-alertes.png` | Les cinq e-mails et leur ordre d'arrivée |
| Moniteurs | `christ-moniteurs.png` | Cinq moniteurs actifs, aucune erreur d'exécution |
| Latence | `jerry-latence-seuil.png` | p50 / p95 / p99 franchissant la ligne de seuil à 1 s |

Requêtes utilisées dans Discover :

```text
# logs-app-* : injection SQL décodée par l'API
query.keyword:*1=1* or query:*UNION* or query:*SLEEP*
# logs-nginx-* : brute-force, latence, panne
uri:"/login" and status:401
request_time > 1
status >= 500
```

L'API écrit l'injection **décodée** dans `query` : `1=1` n'est retrouvé que par le
sous-champ `query.keyword`, le champ texte découpant `1=1` en deux jetons.

## 7.6 Analyse post-incident

**Détection.** Les trois attaques « rapides » (DoS, SQLi, brute-force) sont détectées en moins
d'une minute : leur moniteur s'exécute chaque minute sur une fenêtre d'une minute. INFRA-03 et
INFRA-02 portent sur cinq minutes, car une minute lente ou quelques erreurs isolées ne
justifient pas de réveiller l'astreinte ; le prix est un délai pouvant atteindre cinq minutes.

**Qualification.** Chaque alerte donne directement le chiffre qui la justifie (volume, nombre
de tentatives, IP source, p95, taux d'erreur) et renvoie vers la recherche sauvegardée ou le
panneau à ouvrir. Dans Discover, chaque ligne porte `client_ip`, `client_geo`, `uri`, `status`,
`user_agent` et `request_time` : l'analyste répond à « qui, quoi, quand, avec quel résultat »
sans changer d'outil. La carte place l'attaquant principal (185.220.101.5) en Allemagne.

**Réduction du bruit.** Chaque alerte n'a été émise **qu'une fois**, alors que les conditions
sont restées vraies plusieurs minutes : le throttling de 10 minutes regroupe une attaque en
une notification. Le brute-force est agrégé **par IP** : 40 échecs venant d'une seule
adresse, et non 40 utilisateurs qui se trompent.

**Ce qui ne s'est pas passé comme prévu.**

- **Le site n'a pas seulement ralenti, il a saturé.** Lors de la répétition de midi, le
  p95 était de 2,59 s sans aucun abandon. Le soir, sur une machine plus chargée (RAM utilisée
  à ~75 %), l'API limitée à 5 % de CPU n'a plus suivi 3 requêtes par seconde : la file
  d'attente a grossi, et 815 requêtes sur 1 074 ont été abandonnées par le client au bout de
  12 s (code 499). Le p95 mesuré (12 s) est donc un **plancher** fixé par le délai du client,
  pas la vraie latence. L'alerte reste juste, mais la phase doit être recalibrée sur le PC
  de démonstration (2 req/s ou 10 % de CPU).
- **La panne donne des 502 et des 504.** Selon que Nginx obtient un refus de connexion
  immédiat ou attend la fin de son délai de connexion (5 s), il répond 502 ou 504. Les deux
  sont des 5xx : INFRA-02 les compte de la même façon.
- **Des chiffres vérifiés à la source.** Le 26/11, Jerry a constaté sur sa machine un pic de
  82 000 requêtes par minute pour 30 000 envoyées : Fluent Bit indexait plusieurs fois les gros
  lots du déni de service (§4.5, corrigé par un tampon de 4 Mo). Nous avons donc recompté les
  données de cette Épreuve : 62 924 documents pour 62 929 lignes Nginx, sans doublon. Les
  chiffres de ce dossier sont fiables.
- **Deux chiffres à ne pas confondre.** INFRA-02 mesure 62 % d'erreurs sur cinq minutes,
  alors que la Vue Direction affiche 99,1 % de disponibilité sur trente minutes. Les deux
  sont exacts : la fenêtre n'est pas la même, et la Vue Direction passe bien à l'orange.

**Limites.** Les IP sources sont simulées dans `X-Forwarded-For` ; Nginx n'accepte cet
en-tête que des réseaux privés Docker (`set_real_ip_from`). En production, il faudrait le
restreindre à l'adresse exacte du proxy amont, sinon un attaquant pourrait falsifier son IP.
L'attaquant et la supervision tournent sur la même machine : une attaque lourde consomme
aussi les ressources d'OpenSearch, ce qui ne serait pas le cas avec un collecteur séparé.

## 7.7 Recommandations

- Bloquer l'IP `185.220.101.5` et limiter le débit sur `/login` (`limit_req` dans Nginx).
- Ajouter une règle WAF (ou un filtre en amont) sur `UNION SELECT`, `SLEEP(` et `sqlmap`.
- Ajouter une alerte dédiée « service indisponible » (contrôle de santé de l'API) : la panne
  est aujourd'hui vue à travers les 5xx, avec jusqu'à cinq minutes de délai.
- Recalibrer la phase de latence sur la machine de démonstration et fermer les autres
  applications avant de lancer le scénario.
- ~~Harmoniser les messages~~ **fait le 26/11** : le message Discord d'INFRA-02 donne désormais
  les mêmes chiffres que le mail, et la latence d'INFRA-03 est arrondie par OpenSearch lui-même
  (paramètre `format` du percentile) : « 12.00 s » au lieu de « 12.001999855041504 s ».
- Conserver une vidéo de secours (`attacker/record-demo.sh`) en cas de panne le jour J.

## 7.8 Commandes de rejeu

```bash
docker compose up -d                     # setup recharge moniteurs et tableaux de bord
./scenario.sh                            # 5 phases, pause entre chaque (~20 min)

# Répétition rapide, sans latence ni panne :
./scenario.sh --lines 3000 --no-pause --no-latency --no-outage

# Recalibrage de la phase de latence :
./scenario.sh --latency-rate 2 --latency-seconds 300
```

À lancer **dans un terminal**, depuis la racine du dépôt. Le script lit `NGINX_PORT` dans
`.env` ; il rend toujours le CPU à l'API et la redémarre à la fin.
