# Slides de Klervie : Vue Direction et recherches sauvegardées

**Créneau :** 05:00 à 10:00 (interface, collecte, 2 tableaux de bord), avec Kenneth et Jerry.
**Durée visée pour cette partie :** environ 2 minutes 30 sur les 5.
**Rappel :** les questions de M. ODJO sont individuelles. Chaque membre doit pouvoir expliquer
les deux tableaux de bord, pas seulement le sien.

---

## Slide 1 : Une vue pour la direction, en dix secondes

**Question posée :** le service tient-il ses engagements ?

| Panneau | Ce qu'il mesure | Vert | Orange | Rouge |
|---|---|---|---|---|
| Disponibilité | requêtes sans erreur 5xx | 99,5 % ou plus | 95 % à 99,5 % | moins de 95 % |
| Respect du SLO | requêtes servies en moins de 500 ms | 99 % ou plus | 95 % à 99 % | moins de 95 % |
| Requêtes malveillantes | requêtes aux motifs SEC-01 et SEC-02 | 0 | 1 à 9 | 10 ou plus |
| Requêtes reçues | volume sur la période | sans seuil | sans seuil | sans seuil |

Plus une courbe d'activité dans le temps. Aucune requête technique visible.

**À dire (30 secondes) :** « La direction ne lit pas des logs. Elle veut savoir si le service est
disponible, s'il respecte ses engagements, et s'il est attaqué. Quatre chiffres colorés répondent
à ces trois questions. »

---

## Slide 2 : Comment lire les chiffres (et pourquoi ces choix)

- **Disponibilité et SLO** : un rapport de filtres calculé sur **toute la période affichée**, pas
  sur la dernière minute. Un seul intervalle dégradé ne fait pas passer le chiffre au rouge.
- **Rouge à 95 % de disponibilité** : c'est le seuil de 5 % d'erreurs serveur de l'alerte
  INFRA-02. Le dashboard ne contredit jamais une alerte.
- **« Requêtes malveillantes », pas « incidents »** : le panneau compte des requêtes. Après
  l'Épreuve du feu, il affiche environ 55 requêtes (15 injections SQL et 40 tentatives de
  connexion) pour seulement 2 attaques et 2 alertes. L'appeler « incidents » aurait trompé un
  lecteur non technique.
- **Même requête que les alertes** : le panneau reprend celle de SEC-01 (injection SQL, outil
  sqlmap) et de SEC-02 (échecs de connexion sur `/login`).

**À dire (1 minute) :** « Chaque seuil a une justification. Quand un seuil n'a pas de moniteur
associé, par exemple 1 et 10 pour le compteur, nous le disons : ce sont des valeurs de travail. »

---

## Slide 3 : De la vue d'ensemble à la preuve

**Un tableau de bord répond à "combien ?". Une recherche sauvegardée répond à "qui, quand, avec quoi ?".**

- 9 recherches sur 10 créées, exportées en code (`recherches-sauvegardees.ndjson`).
- Chaque recherche est reliée à une alerte du catalogue : l'alerte dit « le seuil est franchi »,
  la recherche montre la ligne de log exacte.
- Exemples : `03 - SQLi dans l'URI` (SEC-01), `05 - Outil sqlmap`, `06 - Brute-force login`
  (SEC-02), `09 - IP attaquante` pour suivre une source.

**Limites assumées :** la carte des visiteurs attend le filtre GeoIP, et la recherche n° 4
attend l'index des logs de l'API (`logs-app-*`).

**À dire (1 minute) :** « Pendant l'Épreuve du feu, on voit le chiffre monter sur la Vue Direction,
puis on ouvre la recherche correspondante pour prouver l'attaque. »

---

## Fil de la démonstration (pendant le scénario)

1. Ouvrir « Vue Direction », plage **Last 15 minutes**. Montrer l'état normal : disponibilité
   verte, 0 requête malveillante.
2. Quand `scenario.sh` démarre (Gille-Christ et Christ), rafraîchir : le compteur de requêtes
   malveillantes passe à l'orange puis au rouge, la courbe d'activité monte.
3. Ouvrir la recherche `03 - SQLi dans l'URI` puis `06 - Brute-force login` : montrer les lignes de
   log (IP, URL, user-agent `sqlmap`).
4. Si la latence est simulée, le pourcentage du SLO baisse. Le montrer, puis renvoyer à la Vue
   Exploitation (courbe p95) pour le diagnostic technique.

**Avant de passer :** vérifier le réglage de la plage de temps et rafraîchir. Les objets ne
mémorisent pas la plage : elle revient à 15 minutes à l'ouverture dans un nouvel onglet.

---

## Questions probables, avec réponses

**Pourquoi le rouge commence-t-il à 95 % et non à 99 % ?**
Parce que 95 % de disponibilité correspond à 5 % d'erreurs serveur, soit exactement le seuil de
l'alerte INFRA-02. Entre 99,5 % et 95 %, le service est dégradé (orange) mais l'alerte n'est pas
encore déclenchée.

**Quelle différence entre le SLO et une alerte ?**
Le SLO est un engagement mesuré sur une période (99 % des requêtes en moins de 500 ms). L'alerte
est un seuil de réaction rapide (p95 supérieur à 1 s sur 5 minutes). Le SLO est dans la Vue
Direction, l'alerte INFRA-03 dans le catalogue.

**Pourquoi calculer sur toute la période et non sur la dernière minute ?**
Pour éviter qu'un seul instant dégradé affiche un chiffre rouge trompeur. La courbe d'activité
montre ensuite l'évolution dans le temps.

**Pourquoi « requêtes malveillantes » et non « incidents » ?**
Une attaque produit des dizaines de requêtes mais une seule alerte. Compter des requêtes sous le
nom d'incidents surévaluerait la gravité et contredirait les alertes.

**Pourquoi le panneau du SLO est-il orange alors que le service marche ?**
Parce que quelques requêtes dépassent 500 ms (par exemple 5 sur 402, soit 98,8 %). L'orange est le
comportement attendu, pas un défaut : le SLO de 99 % n'est pas tenu.

**Quelle est la différence entre un tableau de bord et une recherche sauvegardée ?**
Le tableau de bord agrège (combien, quelle tendance). La recherche sauvegardée liste des
documents bruts (qui, quand, avec quoi) : c'est la preuve forensique après une alerte.

**Que manque-t-il ?**
La carte des visiteurs, qui dépend du filtre GeoIP, et la dixième recherche, qui dépend de
l'index des logs de l'API. Les deux sont documentées dans le rapport (§5.6).

**Comment les tableaux de bord sont-ils reproductibles ?**
Ils sont exportés en NDJSON dans `dashboards/saved_objects/`, avec leurs références, et
réimportables. Le rechargement automatique (`scripts/setup.sh`) est prévu au J4.
