# 1. Contexte, choix de l'outil et organisation

**Rédacteur : ZANNOU Précieux (chef d'équipe)** · 2 pages

## 1.1 Contexte

Une petite boutique en ligne expose un site web, une API (catalogue de produits, connexion des
clients) et une base de données. Comme beaucoup de PME, elle ne voit ses incidents qu'après
coup : les journaux sont dispersés dans chaque conteneur, personne ne les lit, et une attaque
(déni de service, injection SQL, vol de mots de passe) n'est découverte que lorsque le site
tombe ou que les données ont fuité.

La mission du **Groupe 5** est de lui fournir un **moteur de logs et d'analyse de sécurité** :
centraliser tous les journaux, les rendre interrogeables en quelques secondes, les présenter à
deux publics (direction et exploitation) et **alerter automatiquement** dès qu'un comportement
anormal apparaît. La pile imposée est **OpenSearch + OpenSearch Dashboards**, alimentée par
**Fluent Bit**, sur un seul nœud dont la mémoire Java est limitée à **1,5 Go**.

| Exigence de l'énoncé | Notre réponse | Détail |
|---|---|---|
| Déploiement reproductible, ≥ 2 cibles | `./scripts/init.sh` puis `docker compose up -d` ; 3 cibles (Nginx, API, PostgreSQL) | §2 |
| Durcissement, aucun identifiant par défaut | TLS avec notre propre CA, 5 comptes dédiés aux droits minimaux, aucun secret dans Git | §3 |
| Collecte, parsing, GeoIP | Fluent Bit : logs Nginx, API, système et métriques, enrichis par la géolocalisation | §4 |
| 2 tableaux de bord professionnels | Vue Direction (disponibilité, SLO) et Vue Exploitation (méthodes RED et USE) | §5 |
| ≥ 4 alertes, notification réelle | 5 moniteurs (3 infrastructure, 2 sécurité), e-mail (Mailpit) et Discord | §6 |
| Épreuve du feu | `scenario.sh` : 30 000 requêtes, SQLi, brute-force, site lent, panne ; 5 alertes sur 5 | §7 |

## 1.2 Pourquoi OpenSearch (face à Elastic et Loki)

L'outil était imposé ; nous avons néanmoins vérifié qu'il était le bon choix pour ce besoin,
en le comparant aux deux alternatives les plus courantes.

| Critère | **OpenSearch** (retenu) | Elastic Stack | Grafana Loki |
|---|---|---|---|
| Licence | Apache 2.0, gouvernance ouverte (fondation sous Linux Foundation) | Licences Elastic / SSPL, AGPL en option | AGPL v3 |
| Indexation | Plein texte : chaque champ est indexé | Plein texte (même moteur d'origine) | Seulement les étiquettes ; le texte est parcouru à la requête |
| Recherche forensique (« toutes les requêtes contenant `UNION SELECT` ») | Immédiate | Immédiate | Possible, mais coûteuse sur un gros volume |
| Agrégations (top IP, p95, carte GeoIP) | Natives | Natives | Limitées (champ IP à forte cardinalité) |
| Sécurité (TLS, comptes, rôles) | Plugin Security **inclus** | Incluse dans la licence gratuite | À assurer par un proxy |
| Alertes avec e-mail / webhook | Plugins Alerting + Notifications **inclus** | Connecteurs e-mail et webhook réservés aux offres payantes | Via Ruler + Alertmanager |
| Empreinte mémoire | Élevée (JVM) : ~2,4 Go ici | Élevée (JVM) | Faible |

**Conclusion.** Pour un besoin de **sécurité** (retrouver une charge d'injection, compter des
échecs de connexion par IP, géolocaliser un attaquant), l'indexation plein texte et les
agrégations sont indispensables : Loki serait plus léger, mais moins bon précisément sur ces
questions. Entre les deux moteurs plein texte, OpenSearch fournit gratuitement tout ce que
l'énoncé exige (TLS, rôles, alertes avec notification réelle) sous une licence réellement
libre. Son coût, la mémoire, est maîtrisé : heap de 1,5 Go, plafond du conteneur à 3 Go.

**Pourquoi Fluent Bit (et pas Logstash).** Fluent Bit est écrit en C et consomme ici **21 Mo**
de RAM pour lire quatre sources, parser, géolocaliser et envoyer en TLS ; Logstash, sur JVM,
demande à lui seul environ 1 Go. Sur une machine de 8 Go qui fait déjà tourner OpenSearch,
la différence est décisive.

## 1.3 Organisation de l'équipe et matrice des responsabilités

Sept membres, un rôle principal chacun et un **binôme de secours** sur un autre rôle, pour que
chacun puisse répondre aux questions individuelles sur l'ensemble du projet.

**R** = réalise · **A** = approuve (relecture et fusion) · **C** = consulté · **I** = informé

| Activité | Précieux | Marlyse | Kenneth | Christ | Jerry | Klervie | Gille-Christ |
|---|---|---|---|---|---|---|---|
| Docker Compose, provisioning (`setup`), README | **R / A** | C | C | C | I | I | I |
| Sécurité : TLS, comptes, rôles, réseaux | A | **R** | C | C | I | I | I |
| Infrastructure cible (Nginx, API, PostgreSQL) | R / A | C | **R** | I | I | I | C |
| Collecte Fluent Bit, templates, métriques | A | C | **R** | R | C | I | I |
| GeoIP | A | I | C | **R** | C | C | I |
| Tableaux de bord et recherches | A | I | C | C | **R** | R | C |
| Alertes et notifications | A | C | C | **R** | C | I | C |
| Scénario d'attaque (`scenario.sh`) | A | I | C | C | I | I | **R** |
| Tests sur PC neuf | A | C | **R** | I | I | C | I |
| Rapport (sa section) | **A** | R | R | R | R | R | R |

**Méthode.** Le dépôt Git est la seule source de vérité : chaque tâche se fait sur une branche
`prenom/sujet`, ouverte en *Pull Request* puis relue, testée et fusionnée par le chef
d'équipe. Rien n'est configuré « à la main » dans l'interface sans être exporté dans le dépôt :
le service `setup` recharge à chaque démarrage les templates, tableaux de bord et alertes
versionnés. Un point de quinze minutes chaque soir (fait / demain / blocage) et un point écrit
chaque matin ont rythmé les sept jours du projet.
