# Slides de Précieux : contexte, architecture et conclusion

**Créneaux :** 00:00 à 05:00 (avec Kenneth et Marlyse) puis 18:00 à 20:00 (conclusion).
**Durée visée :** environ 2 minutes au début, 2 minutes à la fin.
**Rappel :** les questions de M. ODJO sont individuelles. Chaque membre doit pouvoir expliquer
tout le projet, pas seulement sa partie.

---

## Slide 1 : Le besoin : voir une attaque pendant qu'elle a lieu

**Idée :** une PME découvre ses incidents après coup. Notre mission : centraliser les logs, les rendre
interrogeables en quelques secondes, et alerter automatiquement.

| Exigence de l'énoncé | Notre réponse |
|---|---|
| Déploiement reproductible, ≥ 2 cibles | 3 commandes, 3 cibles (Nginx, API, PostgreSQL) |
| Durcissement | TLS avec notre CA, 5 comptes au moindre privilège, aucun secret dans Git |
| Collecte, parsing, GeoIP | Fluent Bit : 4 sources, champs typés, géolocalisation |
| 2 tableaux de bord | Vue Direction (SLO) et Vue Exploitation (RED, USE) |
| ≥ 4 alertes, notification réelle | 5 alertes, e-mail et Discord |
| Épreuve du feu | 5 attaques, 5 alertes sur 5 |

**Le chiffre à retenir : 5 alertes sur 5**, chacune reçue une seule fois, pendant l'Épreuve du feu du 25/11.

**À dire (40 secondes) :** « Nous avons construit un moteur de logs et d'analyse de sécurité pour une boutique
en ligne. Tout ce que vous allez voir démarre avec trois commandes, sur un PC neuf, sans un seul clic de
configuration. »

---

## Slide 2 : Pourquoi OpenSearch et Fluent Bit

**Idée :** pour un besoin de sécurité, il faut chercher dans le texte et agréger, pas seulement filtrer.

| | OpenSearch (retenu) | Elastic | Loki |
|---|---|---|---|
| Recherche plein texte (`UNION SELECT`) | immédiate | immédiate | coûteuse |
| Agrégations (top IP, p95, carte) | natives | natives | limitées |
| Sécurité et alertes avec notification | **incluses** | partiellement payantes | à ajouter |
| Licence | Apache 2.0 | Elastic / SSPL / AGPL | AGPL |

**Le chiffre à retenir : 21 Mo de RAM pour Fluent Bit**, contre environ 1 Go pour Logstash. Sur une machine
de 8 Go qui fait déjà tourner OpenSearch (heap 1,5 Go), c'est décisif.

**À dire (40 secondes) :** « Loki serait plus léger, mais il ne sait pas retrouver rapidement une charge
d'injection dans des milliers de lignes. OpenSearch fait tout ce que l'énoncé demande, gratuitement. »

---

## Slide 3 : Une architecture en trois réseaux

**Idée :** la supervision ne partage aucun réseau avec les cibles.

```text
client ──127.0.0.1:8080──▶ nginx (dmz) ──▶ api ──▶ db        (backend : internal, sans Internet)
                      │ access.json (volume, lecture seule)
                      ▼
          fluent-bit ──TLS──▶ opensearch ◀──TLS── dashboards (https, 127.0.0.1)
                                  └──▶ Mailpit (e-mail) · Discord (webhook)     (monitoring)
```

- 9 services, 3 réseaux, 4 volumes, **un seul fichier** `docker-compose.yml`.
- Le service `setup` charge à chaque démarrage les templates, tableaux de bord et alertes versionnés :
  rien n'est configuré à la main (« Monitoring as Code »).

**Le chiffre à retenir : 3 commandes, moins de 4 minutes** sur une installation vierge, pour 2,8 Gio de RAM.

**À dire (40 secondes) :** « Un attaquant qui prendrait la main sur l'API ne verrait ni OpenSearch ni Internet.
Et si on supprime tout, un `docker compose up -d` remet la plateforme exactement dans l'état du dépôt Git. »

---

## Slide 4 (conclusion, 18:00) : Ce que nous retenons

**Idée :** la supervision doit elle-même être supervisée.

- **Comparer ce qui est émis et ce qui est indexé** : un pic de 82 000 requêtes par minute pour 30 000 envoyées
  a révélé que Fluent Bit indexait plusieurs fois les gros lots (corrigé : 30 357 documents pour 30 357 lignes).
- **Tester dans les conditions exactes de la démo** : bash remplaçait notre variable `LINES` par la hauteur du
  terminal, et le DoS n'envoyait que 24 requêtes.
- **Le texte intégral a ses pièges** : `1=1` découpé en deux mots, 13 injections sur 15 détectées, puis 15 sur 15.

**En production, nous ajouterions :** trois nœuds avec réplication, une politique de rétention (ISM), un coffre
pour les secrets, un blocage automatique de l'attaquant et la détection d'anomalies.

**À dire (1 minute 30) :** « Chacun de ces bugs a été trouvé par un membre de l'équipe en testant, pas en relisant.
C'est la principale leçon de ce projet. »

---

## Questions probables, avec réponses

**Pourquoi un seul nœud ?** C'est la contrainte de l'énoncé (heap limitée à 1,5 Go). Les index ont 0 réplique,
le cluster est vert ; en production, il en faudrait trois (§8.4).

**Que se passe-t-il au premier démarrage ?** `init.sh` crée un `.env` avec des mots de passe forts et les
certificats ; `docker compose up -d` démarre les cibles, OpenSearch, charge les comptes, puis `setup` télécharge
la base GeoIP et charge templates, tableaux de bord et alertes. Fluent Bit ne démarre que si `setup` a réussi.

**Comment avez-vous travaillé à sept ?** Une branche par tâche, une Pull Request relue et testée avant chaque
fusion, un point de quinze minutes chaque soir. Le dépôt Git est la seule source de vérité.
