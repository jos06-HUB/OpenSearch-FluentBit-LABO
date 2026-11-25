# `docs/` — Rapport, captures et présentation

Rapport technique : **15 à 20 pages**, PDF, à rendre **24 h avant la Séance 4**.
Chacun rédige sa partie **au fil de l'eau** (pas le dernier jour) et dépose ses captures dans `docs/captures/` (nommées `role-sujet.png`).

| § | Section (imposée) | Rédacteur | Pages | Statut |
|---|---|---|---|---|
| 1 | Contexte, outil (OpenSearch vs Loki/Elastic), matrice des responsabilités | Précieux | 2 | [ ] |
| 2 | Schéma d'architecture technique, flux réseau, infrastructure cible | Précieux + Kenneth | 2 | [ ] |
| 3 | Guide de durcissement et mesures de sécurité | Marlyse | 3 | [x] rédigé et validé ([3-guide-durcissement.md](3-guide-durcissement.md)), 6 captures générées |
| 4 | Analyse des logs collectés (pipeline, parsing, GeoIP) | Kenneth | 2-3 | [ ] |
| 5 | Justification des dashboards (USE/RED/SLO) | Jerry + Klervie | 3 | [ ] |
| 6 | Catalogue des alertes et protocole d'incident | Christ | 2-3 | [ ] |
| 7 | Dossier de l'Épreuve du feu (déroulé, preuves, post-mortem) | Gille-Christ | 3 | [x] rédigé avec l'Épreuve du feu du 25/11 (5 alertes sur 5), 13 captures ([7-epreuve-du-feu.md](7-epreuve-du-feu.md)) |
| 8 | Bilan critique et recommandations | Tous | 1-2 | [ ] |
| — | Mise en page, annexes, relecture | Kenneth (relu par Précieux) | — | [ ] |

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
