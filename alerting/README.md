# `alerting/` — Alerting & Notifications

**Responsable : TOBOULA Christ** · Secours : BOUKARI Marlyse
**Appui :** Christ aide aussi Kenneth sur la collecte Fluent Bit (voir `fluent-bit/README.md`), priorité de J1 à J3.
**Objectif :** au moins 4 alertes documentées (2 infrastructure, 2 sécurité) avec une notification réelle (Pilier 4 — 3 pts).

## Déjà en place
**Mailpit** tourne : interface sur http://localhost:8025, SMTP sur `mailpit:1025` (réseau `monitoring`).

## Déjà en place (PR `christ/alerting-et-collecte`)
- `channels/` : compte SMTP Mailpit, canal e-mail et canal webhook Discord. L'URL du webhook
  est un placeholder `${DISCORD_WEBHOOK_URL}` substitué depuis `.env` au chargement.
- `monitors/` : les 5 alertes en JSON (INFRA-01, INFRA-02, SEC-01, SEC-02 + INFRA-03 latence
  en bonus) avec seuils, fenêtres, sévérités, agrégation par IP pour SEC-02 et throttling
  de 10 min sur chaque action.
- `scripts/setup-alerts.sh` : charge ou met à jour canaux et moniteurs via l'API OpenSearch
  (idempotent, aucun secret affiché).
- `scripts/test-webhook.sh` : message de test vers le salon Discord, URL lue dans `.env`.
- `../fluent-bit/christ/` : complément collecte (GeoIP, forward, logs système, métriques USE,
  enrichissement, mapping `geo_point`) à intégrer par Kenneth.
- `../docs/rapport/6-catalogue-alertes.md` : section 6 du rapport (matrice, justification des
  seuils, protocole d'incident).

## À livrer
- [x] **J1** — Serveur Discord `G5 - Monitoring & Alertes`, salon `#alertes` et webhook `Spidey Bot` créés ;
      URL dans `.env` (`DISCORD_WEBHOOK_URL`), **jamais dans Git**
      → message de test reçu dans `#alertes` (HTTP 204) ; reprise possible avec `scripts/test-webhook.sh`
- [x] **J3** — `channels/` : canal SMTP → Mailpit et canal webhook → Discord (plugin *Notifications*)
- [x] **J3** — 2 premières alertes fonctionnelles (INFRA-01 et SEC-01)
- [x] **J3** — **Case Discord** : le canal `channel-discord` est câblé dans les 5 moniteurs
      (actions `Message Discord`) ; webhook renseigné dans `.env` et testé (HTTP 204)
- [x] **J3** — INFRA-03 (bonus) : latence p95 > 1 s / 5 min, `monitors/INFRA-03-latence.json`
- [x] **J4** — `monitors/` : les alertes finales en JSON (rechargées par `setup-alerts.sh`)

| ID | Type | Condition | Seuil | Fenêtre | Sévérité |
|---|---|---|---|---|---|
| INFRA-01 | Volume anormal (DoS) | nombre de requêtes Nginx | > 2000 / min | 1 min | 1 Critique |
| INFRA-02 | Taux d'erreurs 5xx | 5xx / total | > 5 % | 5 min | 2 Haute |
| SEC-01 | Injection SQL | `uri` contient `UNION`, `SELECT`, `OR 1=1`, `SLEEP`, `information_schema` ou UA `sqlmap` | ≥ 5 | 1 min | 1 Critique |
| SEC-02 | Brute-force login | `/login` + statut 401, **par IP** (bucket-level) | > 20 | 1 min | 2 Haute |
| INFRA-03 (bonus) | Latence | p95 `request_time` | > 1 s | 5 min | 3 |

- [x] **J4** — Réduction du bruit : fenêtre dans la requête (`now-5m`), fréquence du moniteur, *throttling* (1 notification / 10 min), regroupement par IP
- [ ] *(Bonus, non réalisé : recommandation du §8.4)* Détecteur **Anomaly Detection** sur le volume de requêtes
- [x] Rapport : **Catalogue des alertes et protocole d'incident** (`docs/rapport/6-catalogue-alertes.md`)

## Terminé quand
Pendant `scenario.sh`, un e-mail arrive dans Mailpit **et** un message dans Discord, avec l'heure, la règle et le détail utile (IP, URL).

## À savoir pour l'oral
OpenSearch n'a pas de clause `for:` comme Prometheus : la persistance est obtenue par la **fenêtre de temps** de la requête
combinée à la **fréquence** du moniteur et au **throttling** des actions.
