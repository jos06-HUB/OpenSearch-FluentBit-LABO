# `alerting/` — Alerting & Notifications

**Responsable : TOBOULA Christ** · Secours : BOUKARI Marlyse
**Appui :** Christ aide aussi Kenneth sur la collecte Fluent Bit (voir `fluent-bit/README.md`), priorité de J1 à J3.
**Objectif :** au moins 4 alertes documentées (2 infrastructure, 2 sécurité) avec une notification réelle (Pilier 4 — 3 pts).

## Déjà en place
**Mailpit** tourne : interface sur http://localhost:8025, SMTP sur `mailpit:1025` (réseau `monitoring`).

## À livrer
- [ ] **J1** — Créer un serveur/salon Discord d'équipe + webhook ; URL dans `.env` (`DISCORD_WEBHOOK_URL`), **jamais dans Git**
- [ ] **J3** — `channels/` : canal SMTP → Mailpit et canal webhook → Discord (plugin *Notifications*)
- [ ] **J3** — 2 premières alertes fonctionnelles (INFRA-01 et SEC-01)
- [ ] **J4** — `monitors/` : les alertes finales en JSON (rechargées par `scripts/setup.sh`)

| ID | Type | Condition | Seuil | Fenêtre | Sévérité |
|---|---|---|---|---|---|
| INFRA-01 | Volume anormal (DoS) | nombre de requêtes Nginx | > 2000 / min | 1 min | 1 Critique |
| INFRA-02 | Taux d'erreurs 5xx | 5xx / total | > 5 % | 5 min | 2 Haute |
| SEC-01 | Injection SQL | `uri` contient `UNION`, `SELECT`, `OR 1=1`, `SLEEP`, `information_schema` ou UA `sqlmap` | ≥ 5 | 1 min | 1 Critique |
| SEC-02 | Brute-force login | `/login` + statut 401, **par IP** (bucket-level) | > 20 | 1 min | 2 Haute |
| *INFRA-03 (bonus)* | Latence | p95 `request_time` | > 1 s | 5 min | 3 |

- [ ] **J4** — Réduction du bruit : fenêtre dans la requête (`now-5m`), fréquence du moniteur, *throttling* (1 notification / 10 min), regroupement par IP
- [ ] *(Bonus)* Détecteur **Anomaly Detection** sur le volume de requêtes
- [ ] Rapport : **Catalogue des alertes et protocole d'incident** (pour chaque alerte : pourquoi ce seuil, que fait l'analyste quand elle arrive)

## Terminé quand
Pendant `scenario.sh`, un e-mail arrive dans Mailpit **et** un message dans Discord, avec l'heure, la règle et le détail utile (IP, URL).

## À savoir pour l'oral
OpenSearch n'a pas de clause `for:` comme Prometheus : la persistance est obtenue par la **fenêtre de temps** de la requête
combinée à la **fréquence** du moniteur et au **throttling** des actions.
