# `docs/` — Rapport, captures et présentation

Rapport technique : **15 à 20 pages**, PDF, à rendre **24 h avant la Séance 4**.
**PDF :** `python3 scripts/build-rapport.py . docs/rapport/rapport-groupe5.pdf` (paquets `python3-markdown` et `weasyprint`) assemble les sections 1 à 8, avec la page de titre et le sommaire. Objectif : 20 pages au plus.
Chacun rédige sa partie **au fil de l'eau** (pas le dernier jour) et dépose ses captures dans `docs/captures/` (nommées `role-sujet.png`).

| § | Section (imposée) | Rédacteur | Pages | Statut |
|---|---|---|---|---|
| 1 | Contexte, outil (OpenSearch vs Loki/Elastic), matrice des responsabilités | Précieux | 2 | [x] rédigé ([1-contexte-outil.md](1-contexte-outil.md)) |
| 2 | Schéma d'architecture technique, flux réseau, infrastructure cible | Précieux + Kenneth | 2 | [x] rédigé ([2-architecture.md](2-architecture.md)) |
| 3 | Guide de durcissement et mesures de sécurité | Marlyse | 3 | [x] rédigé et validé ([3-guide-durcissement.md](3-guide-durcissement.md)), 6 captures générées |
| 4 | Analyse des logs collectés (pipeline, parsing, GeoIP) | Kenneth | 2-3 | [x] rédigé avec les volumes du 25/11 ([4-analyse-logs.md](4-analyse-logs.md)) |
| 5 | Justification des dashboards (USE/RED/SLO) | Jerry + Klervie | 3 | [x] §5.3 Vue Exploitation (Épreuve du feu complète, Fluent Bit corrigé) et §5.4 Vue Direction (Épreuve du 25/11) ([5-justification-dashboards.md](5-justification-dashboards.md)) |
| 6 | Catalogue des alertes et protocole d'incident | Christ | 2-3 | [x] résultats réels de l'Épreuve du feu et correction SEC-01 ([6-catalogue-alertes.md](6-catalogue-alertes.md)) |
| 7 | Dossier de l'Épreuve du feu (déroulé, preuves, post-mortem) | Gille-Christ | 3 | [x] rédigé avec l'Épreuve du feu du 25/11 (5 alertes sur 5), 13 captures ([7-epreuve-du-feu.md](7-epreuve-du-feu.md)) |
| 8 | Bilan critique et recommandations | Tous | 1-2 | [x] rédigé, retours individuels à ajouter en 8.5 ([8-bilan.md](8-bilan.md)) |
| — | Mise en page, annexes, relecture | Kenneth (relu par Précieux) | — | [x] PDF généré par `scripts/build-rapport.py` |

## Présentation (25 min)
| Créneau | Contenu | Intervenants |
|---|---|---|
| 00:00-05:00 | Contexte, architecture, sécurité | Précieux, Kenneth, Marlyse |
| 05:00-10:00 | Interface, collecte, 2 tableaux de bord | Kenneth, Jerry, Klervie |
| 10:00-18:00 | Épreuve du feu en direct | Gille-Christ, Christ |
| 18:00-20:00 | Conclusion, retour d'expérience | Précieux |
| 20:00-25:00 | Questions individuelles | Tous |

Chacun prépare 2-3 slides sur sa partie dans `docs/slides/`.
**Chacun doit savoir lancer le projet et expliquer l'ensemble** : les questions sont individuelles.
