# 7. Dossier de l'Épreuve du feu

**Rédacteur : GANSE Gille-Christ** · 3 pages · Soutenance : créneau 10:00 → 18:00

> Les champs marqués `[À COMPLÉTER LE J]` doivent être renseignés avec les valeurs réelles
> observées pendant la démonstration (heure, nombre de lignes, nom de l'alerte).

## 7.1 Objectif et périmètre

Le cahier des charges (Pilier 5, 3 points) exige la démonstration en direct d'une attaque
réaliste, de la détection de l'anomalie par OpenSearch, du déclenchement de l'alerte et de
la remise à l'analyste des éléments nécessaires à la réaction.

Le scénario retenu est une **attaque web à trois temps**, exécutée par `scenario.sh` depuis
le réseau `dmz` contre notre propre infrastructure (Nginx → API → PostgreSQL) :

1. un **déni de service** par saturation de requêtes (30 000 lignes de log générées) ;
2. une **injection SQL** sur le paramètre `search` de `/products` ;
3. un **brute-force** sur `/login` produisant des statuts 401.

Aucune cible externe n'est sollicitée. Les adresses utilisées dans l'en-tête
`X-Forwarded-For` sont des IP publiques géolocalisables (et non les plages réservées
RFC 5737) ; elles servent uniquement à rendre la carte GeoIP significative.

## 7.2 Chaîne de détection mise en œuvre

```text
scenario.sh  ──HTTP──▶  nginx (logs JSON)  ──▶  Fluent Bit (parse, GeoIP)
                                                      │
                                                      ▼
                                               OpenSearch  ──▶  Dashboards (Discover)
                                                      │
                                                      ├──▶  moniteur INFRA-01 (volume)
                                                      ├──▶  moniteur SEC-01  (SQLi)
                                                      └──▶  moniteur SEC-02  (brute-force)
                                                                │
                                                                ▼
                                                  Mailpit + webhook Discord
```

La valeur ajoutée du scénario est qu'il **exerce les trois familles d'alertes** du catalogue
(2 infrastructure, 2 sécurité) sans modifier la configuration de la stack : la preuve est
donc reproductible sur une installation neuve.

## 7.3 Scénario technique

| Phase | Technique | Entrée | Effet observable | Alerte |
|---|---|---|---|---|
| 0 | Pré-vérification | `GET /health` | Cible joignable, conteneurs `healthy` | — |
| 1 | DoS — rafale `curl` parallèle (`xargs -P 16`), 10 IP sources | 30 000 requêtes | ≥ 30 000 lignes dans `access.json`, pic de débit | INFRA-01 |
| 2 | SQLi — `' OR 1=1--`, `UNION SELECT`, `SLEEP(5)`, `information_schema`, UA `sqlmap` | 15 requêtes | Motifs recherchables en texte intégral | SEC-01 |
| 3 | Brute-force — 40 mots de passe, IP unique `185.220.101.5` | 40 × 401 | Agrégation par IP > 20 sur 1 min | SEC-02 |
| 4 | Restitution | Requêtes Dashboards, Mailpit, Discord | Preuves capturées | — |

Le trafic normal (`scripts/traffic.sh`, 2 req/s) est volontairement maintenu pendant la
démonstration : il sert de **référence** pour montrer que les seuils ne se déclenchent pas
en fonctionnement nominal. C'est l'argument de réduction du bruit.

## 7.4 Déroulé et chronologie

| Heure | Événement | Observation | Capture |
|---|---|---|---|
| `[À COMPLÉTER LE J]` | Lancement du trafic normal | ~2 req/s, statuts 2xx | gille-01 |
| `[À COMPLÉTER LE J]` | Phase 1 — DoS | `[À COMPLÉTER LE J]` lignes en `[À COMPLÉTER LE J]` s | gille-01 |
| `[À COMPLÉTER LE J]` | Réception INFRA-01 | `[À COMPLÉTER LE J]` (délai : `[À COMPLÉTER LE J]`) | gille-04 |
| `[À COMPLÉTER LE J]` | Phase 2 — SQLi | `[À COMPLÉTER LE J]` occurrences | gille-02 |
| `[À COMPLÉTER LE J]` | Réception SEC-01 | `[À COMPLÉTER LE J]` | gille-04 |
| `[À COMPLÉTER LE J]` | Phase 3 — Brute-force | `[À COMPLÉTER LE J]` × 401 | gille-03 |
| `[À COMPLÉTER LE J]` | Réception SEC-02 | `[À COMPLÉTER LE J]` | gille-05 |

## 7.5 Preuves de détection

Les captures sont conservées dans `docs/captures/` avec le préfixe `gille-` :

| Preuve | Fichier | Ce qu'elle démontre |
|---|---|---|
| Pic de volume | `gille-01-volume.png` | Écart net entre trafic normal et rafale |
| Recherche SQLi | `gille-02-sqli.png` | Recherche instantanée des motifs malveillants |
| Brute-force | `gille-03-bruteforce.png` | 401 agrégés par IP source |
| E-mail d'alerte | `gille-04-alerte-mail.png` | Notification réelle dans Mailpit |
| Webhook | `gille-05-alerte-discord.png` | Notification externe reçue |
| Console | `gille-06-scenario-terminal.png` | Compteurs et phases du script |

Requêtes utilisées dans Discover (à recopier telles quelles le jour J) :
```text
uri: *UNION* or uri: *SLEEP* or uri: *information_schema* or user_agent: *sqlmap*
query: *UNION* or query: *SLEEP* or query: *information_schema* or user_agent: *sqlmap*
event: login_failed
uri: "/login" and status: 401
```
L'API de Kenneth écrit l'injection **décodée** dans `query` et les échecs de connexion
dans `event: login_failed` : ces deux champs sont plus fiables que `uri`, encodée par Nginx.

## 7.6 Analyse post-incident

**Détection.** Le délai entre l'envoi des requêtes et l'apparition du pic dans Discover dépend
de la fréquence du pipeline Fluent Bit et de la fenêtre du moniteur (1 minute pour INFRA-01).
Ce délai est mesuré pendant la démo et annoté dans le tableau §7.4.

**Qualification.** Chaque ligne de log porte `client_ip`, `uri`, `status`, `user_agent` et
`request_time`. L'analyste peut donc répondre aux questions « qui, quoi, quand, quel résultat »
sans ouvrir une seconde source de données : c'est le bénéfice direct du parsing JSON de Nginx.

**Réduction du bruit.** Le trafic normal à 2 req/s reste très en dessous du seuil de
2 000 req/min. La fenêtre d'1 minute et le throttling des actions évitent d'émettre une
alerte par rafale. Le brute-force est agrégé **par IP** : une seule IP franchit le seuil,
ce qui évite de confondre 40 utilisateurs légitimes avec une attaque.

**Limites.** Les IP sources sont simulées dans `X-Forwarded-For`. Nginx n'accepte cet en-tête
que des proxys de confiance (`set_real_ip_from` limité aux réseaux privés Docker) : `client_ip`
contient donc l'IP publique simulée, ce qui a été vérifié dans les logs Nginx et API.
En production, il faudrait restreindre `set_real_ip_from` à l'adresse exacte du proxy amont,
sinon un attaquant pourrait falsifier son IP.

## 7.7 Recommandations

- Bloquer l'IP source `185.220.101.5` et ajouter une règle de limitation de débit sur `/login`.
- Ajouter une règle WAF (ou un filtre Fluent Bit) sur `UNION SELECT`, `SLEEP(` et `sqlmap`.
- Garder `traffic.sh` comme **tests de non-régression** : après chaque modification des
  moniteurs, le trafic normal ne doit déclencher aucune alerte.
- Conserver une vidéo de secours (`attacker/record-demo.sh`) en cas de panne réseau le jour J.

## 7.8 Commandes de rejeu

```bash
./scripts/preflight.sh && docker compose up -d
./scripts/traffic.sh --rate 2 &
./scenario.sh --lines 30000

# Variante rapide (répétition) :
./scenario.sh --lines 3000 --no-pause

# Depuis le conteneur attacker (sans rien installer sur le PC) :
docker compose --profile attack run --rm attacker ./scenario.sh --lines 30000
```
