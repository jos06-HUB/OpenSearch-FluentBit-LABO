# Épreuve du feu — Guide de démonstration (créneau 10 → 18 min)

**Responsable : GANSE Gille-Christ** · Binôme de soutenance : TOBOULA Christ · Secours : AKIBODE Klervie

## 1. Principe

`scenario.sh` génère un trafic **uniquement dirigé vers notre propre cible Docker** (`nginx`, réseau `dmz`).
Il produit cinq familles d'événements distinctes, chacune correspondant à une alerte du catalogue :

| Phase | Événement | Volume | Alerte attendue | Seuil |
|---|---|---|---|---|
| 1 | Déni de service (rafale HTTP, 10 IP publiques simulées) | 30 000 requêtes → ≥ 30 000 lignes dans `access.json` | `INFRA-01` Volume anormal | > 2 000 req/min sur 1 min |
| 2 | Injection SQL (`' OR 1=1--`, `UNION SELECT`, `SLEEP(5)`, `information_schema`, UA `sqlmap`) | ≥ 15 requêtes | `SEC-01` Injection SQL | ≥ 5 occurrences sur 1 min |
| 3 | Brute-force `/login` (statuts 401, IP unique) | 40 tentatives | `SEC-02` Brute-force | > 20 statuts 401 / IP sur 1 min |
| 4 | Site lent : CPU de l'API limité à 5 % (`docker update --cpus`) | 3 req/s pendant 6 min | `INFRA-03` Latence p95 | p95 `request_time` > 1 s sur 5 min |
| 5 | Panne de l'API : conteneur `g5-api` arrêté, Nginx répond 502 ou 504 | 5 req/s pendant 60 s | `INFRA-02` Erreurs 5xx | > 5 % de 5xx sur 5 min |

Les phases 4 et 5 viennent **après** le DoS : leurs fenêtres de 5 min ne contiennent plus les 30 000 requêtes,
sinon elles noieraient les requêtes lentes et les 5xx. L'API est toujours rétablie à la fin (CPU restauré,
conteneur redémarré, Nginx rechargé), même après un Ctrl+C.

L'objectif pédagogique n'est pas de « casser » la stack mais de **prouver que la chaîne complète fonctionne** :
requête HTTP → log JSON Nginx → Fluent Bit → OpenSearch → moniteur → notification Mailpit/Discord.

## 2. Prérequis (à vérifier avant de monter sur l'estrade)

```bash
cp .env.example .env        # mots de passe personnalisés, jamais versionnés
./scripts/preflight.sh      # tout doit être [OK]
docker compose up -d
docker compose ps           # opensearch, dashboards, nginx, db, mailpit : healthy
curl http://localhost:8080/health
```

Si l'API de Kenneth est branchée, valider aussi :
```bash
curl "http://localhost:8080/products?search=test"
curl -sS -o /dev/null -w '%{http_code}\n' -X POST http://localhost:8080/login \
  -H 'Content-Type: application/json' -d '{"username":"alice","password":"bad"}'
```
Le second appel doit renvoyer `401` : c'est ce code qui alimente l'alerte `SEC-02`.

## 3. Lancement

Depuis l'hôte (Cas normal pour la démo) :
```bash
./scenario.sh                         # 30 000 lignes, pauses entre les phases
./scenario.sh --lines 3000 --no-pause # répétition rapide (réglage / répétition)
```

Depuis le conteneur `attacker` (une fois le service intégré par Précieux) :
```bash
docker compose --profile attack build attacker
docker compose --profile attack run --rm attacker ./scenario.sh --lines 30000
```

Options utiles : `--url`, `--parallel`, `--sqli`, `--brute`, `--no-latency`, `--latency-seconds`,
`--no-outage`, `--outage-seconds`, `--no-pause`, `--quiet`, `--help`.
Le script affiche un récapitulatif des codes HTTP à la fin de chaque phase et s'arrête
immédiatement si la cible est injoignable.

> **⚠️ Ne jamais combiner `--no-latency` avec la panne.** La phase « site lent » (6 min) sert aussi
> à éloigner la panne du DoS. Sans elle, la panne tombe dans la même fenêtre de 5 minutes que les
> 30 000 requêtes : 300 erreurs sur environ 30 000 requêtes font 1 %, sous le seuil de 5 %, et
> **INFRA-02 ne sonne pas** (constaté le 26/11). Pour un essai court, utiliser
> `--no-latency --no-outage`, ou rejouer la panne seule avec `--lines 10 --sqli 1 --brute 1 --no-latency`.

**Trafic normal de fond** (à lancer dans un second terminal pendant la démo, ou pour les tests de J1) :
```bash
./scripts/traffic.sh --rate 2          # Ctrl+C pour arrêter et voir le résumé
```

## 4. Déroulé recommandé pour les 8 minutes de démo

| Minute | Action | Ce que montre l'écran |
|---|---|---|
| 10:00 | Ouvrir `https://localhost:5601` → Discover | Index `logs-nginx-*`, trafic normal visible |
| 10:30 | Lancer `./scripts/traffic.sh --rate 2` en fond | Quelques centaines de lignes, statuts 2xx |
| 11:00 | Lancer `./scenario.sh` et lire la Phase 0 | Cible `healthy`, annonce des 5 phases |
| 11:30 | Phase 1 — DoS | Compteur qui monte, 10 IP `X-Forwarded-For`, pic dans Discover |
| 12:30 | Montrer le volume | `_count` par minute : pic > 2 000 |
| 13:00 | Phase 2 — SQLi | Requêtes `UNION`, `SLEEP`, UA `sqlmap` |
| 13:30 | Recherche dans Discover | `uri: *UNION* or uri: *SLEEP* or user_agent: *sqlmap*` |
| 14:30 | Phase 3 — Brute-force | 401 en rafale depuis `185.220.101.5` |
| 15:30 | Ouvrir Mailpit `http://localhost:8025` | Notification `INFRA-01` / `SEC-01` / `SEC-02` reçue (`INFRA-03` et `INFRA-02` arrivent après les phases 4 et 5) |
| 16:30 | Ouvrir le salon Discord | Message webhook équivalent |
| 17:00 | Synthèse | Chronologie, cause, impact, action corrective |

## 5. Requêtes à recopier dans OpenSearch Dashboards

```text
# Volume total (comparer avant / pendant l'attaque)
status:*
# Injection SQL dans l'URI (URI encodée par Nginx)
uri: *UNION* or uri: *SELECT* or uri: *SLEEP* or uri: *information_schema* or user_agent: *sqlmap*
# Injection SQL décodée dans le champ query de l'API (plus fiable)
query: *UNION* or query: *SLEEP* or query: *information_schema* or query.keyword: *1=1* or user_agent: *sqlmap*
# Motif exact avec espace littéral (envoyé via --request-target)
uri: *"OR 1=1"*
# Brute-force : échecs de login côté API
event: login_failed
uri: "/login" and status: 401
# Site lent (INFRA-03) et panne de l'API (INFRA-02)
request_time > 1
status >= 500
# Répartition géographique des IP simulées (champ X-Forwarded-For ou client_ip)
client_ip: *
```

Selon le mapping retenu par Kenneth et Christ (J2), le champ d'IP peut s'appeler
`client_ip`, `x_forwarded_for` ou `source.ip`. Adapter la requête au nom réel de l'index pattern.

## 6. Preuves à capturer (`docs/captures/`, préfixe `gille-`)

1. `gille-01-volume.png` — graphique `_count` par minute avant/pendant le DoS.
2. `gille-02-sqli.png` — résultats de la recherche SQLi dans Discover.
3. `gille-03-bruteforce.png` — 401 groupés par IP.
4. `gille-04-alerte-mail.png` — e-mail reçu dans Mailpit avec horodatage.
5. `gille-05-alerte-discord.png` — message du webhook Discord.
6. `gille-06-scenario-terminal.png` — sortie du script avec les compteurs.

## 7. Analyse post-incident (à raconter à l'oral)

- **Détection** : quelle alerte est arrivée en premier, à quelle heure, avec quel délai ?
- **Qualification** : IP, URI, User-Agent, statut, nombre d'occurrences.
- **Bruit** : le trafic normal (`traffic.sh`) déclenche-t-il une alerte ? Non : le seuil
  `INFRA-01` est à 2 000 req/min, largement au-dessus de 2 req/s. C'est la justification
  du seuil et de la fenêtre d'1 minute.
- **Limite** : les IP sont simulées par `X-Forwarded-For`. La géolocalisation n'est
  pertinente que si Nginx est configuré avec `real_ip_header X-Forwarded-For` et un
  `set_real_ip_from` adapté (à valider avec Kenneth).
- **Action corrective** : bloquer l'IP `185.220.101.5`, ajouter une règle WAF sur les
  motifs SQLi, augmenter le throttling de l'alerte volume.

## 8. Vidéo de secours (J6)

Si la démo en direct échoue (stack ou réseau), montrer la vidéo de l'Épreuve du feu complète,
enregistrée le 26/11 (11 min 34, les 5 alertes reçues). Pour en refaire une :
```bash
./attacker/record-demo.sh                        # X11 : enregistre ; Wayland : explique la marche à suivre
./attacker/record-demo.sh --verifier <fichier>   # vérifie que la vidéo n'est pas noire
```
Sous **Wayland** (GNOME récent), `ffmpeg x11grab` n'enregistre que du **noir** : utiliser l'enregistreur
du bureau (touche « Impr écran », icône caméra, « Écran »), puis lancer `./scenario.sh --no-pause`.
Attendre 10 minutes après un scénario précédent, sinon le throttling bloque les notifications.
Prévoir aussi une capture d'écran statique de chaque preuve (§6) en secours ultime.

## 9. Dépannage

| Symptôme | Cause probable | Correctif |
|---|---|---|
| `/health` renvoie 000 | Nginx non démarré ou port différent | `docker compose up -d`, vérifier `NGINX_PORT` dans `.env` |
| 30 000 lignes attendues, moins observées | `xargs` absent ou concurrence trop faible | installer `findutils`, augmenter `--parallel` |
| Aucune alerte mail | Canal Mailpit non créé | voir `alerting/README.md` (Christ) |
| IP géolocalisées en « Unknown » | `real_ip` non configuré dans Nginx | voir `targets/README.md` (Kenneth) |
| API toujours arrêtée après un arrêt brutal du script | Phase 5 interrompue (kill -9, coupure) | `docker start g5-api && docker exec g5-nginx nginx -s reload` |
| Requêtes SQLi encodées non trouvées | Pas de décodage d'URI dans Fluent Bit | rechercher les mots-clés seuls ou utiliser `--request-target` |
