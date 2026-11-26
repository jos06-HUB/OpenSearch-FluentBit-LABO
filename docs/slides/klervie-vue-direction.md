# Slides de Klervie : Vue Direction et recherches sauvegardées

**Créneau :** 05:00 à 10:00 (interface, collecte, 2 tableaux de bord), avec Kenneth et Jerry.
**Durée visée pour cette partie :** environ 1 minute 30, à caler avec Kenneth et Jerry (trois voix pour cinq minutes).
**Rappel :** les questions de M. ODJO sont individuelles. Chaque membre doit pouvoir expliquer
les deux tableaux de bord, pas seulement le sien.

---

## Slide 1 : Le service tient-il ses engagements ? Réponse en dix secondes

**Idée :** la direction ne lit pas des logs. Quatre chiffres colorés, une courbe et une carte.

![La Vue Direction juste après l'Épreuve du feu](../captures/klervie-vue-direction-v2.png)

| Panneau | Ce qu'il mesure | Vert | Orange | Rouge |
|---|---|---|---|---|
| Disponibilité | requêtes sans erreur 5xx | 99,5 % ou plus | 95 % à 99,5 % | moins de 95 % |
| Respect du SLO | requêtes servies en moins de 500 ms | 99 % ou plus | 95 % à 99 % | moins de 95 % |
| Requêtes malveillantes | requêtes aux motifs SEC-01 et SEC-02 | 0 | 1 à 9 | 10 ou plus |
| Requêtes reçues | volume sur la période | sans seuil | sans seuil | sans seuil |

**Le chiffre à retenir : 99,1 % de disponibilité, 95,9 % de SLO, 55 requêtes malveillantes**
sur les 30 minutes de l'Épreuve du feu. Avant le scénario : 100 % et 0.

**À dire (30 secondes) :** « La direction veut savoir trois choses : le service est-il disponible,
respecte-t-il ses engagements, est-il attaqué ? Après l'Épreuve du feu, chaque couleur s'explique par
un événement réel : la panne de l'API fait passer la disponibilité à l'orange, le site lent fait sortir
le SLO du vert, les attaques font passer le compteur au rouge. »

---

## Slide 2 : Un tableau de bord qui ne contredit jamais une alerte

**Idée :** chaque seuil a une justification, et les mêmes requêtes servent aux alertes et aux panneaux.

- **Rouge à 95 % de disponibilité** : c'est le seuil de 5 % d'erreurs serveur de l'alerte INFRA-02.
- **Calcul sur toute la période affichée**, pas sur la dernière minute : un seul intervalle dégradé
  ne fait pas passer le chiffre au rouge.
- **« Requêtes malveillantes », pas « incidents »** : 55 requêtes (15 injections SQL et 40 tentatives
  de connexion) pour 2 attaques et 2 alertes. Les appeler « incidents » tromperait un lecteur non technique.
- **Même requête que les alertes** : le compteur reprend celle de SEC-01 (motifs d'injection SQL,
  outil sqlmap) et de SEC-02 (échecs de connexion sur `/login`).

**Le chiffre à retenir : 99,1 % ici, 62 % d'erreurs pour INFRA-02, et pas de contradiction.**
Le tableau couvre 30 minutes, le moniteur les 5 dernières : l'alerte réagit vite, la Vue Direction
résume la période.

**À dire (30 secondes) :** « Un dirigeant qui voit 99,1 % pourrait croire que l'alerte s'est trompée.
Ce n'est pas le cas : ce ne sont pas les mêmes fenêtres de temps, et chaque libellé l'indique. »

---

## Slide 3 : Du chiffre à la preuve, et d'où vient le trafic

**Idée :** un tableau de bord répond à « combien ? », une recherche sauvegardée à « qui, quand, avec quoi ? ».

![Origine des visiteurs (GeoIP)](../captures/klervie-carte-visiteurs.png)

- **10 recherches sur 10**, exportées en code (`recherches-sauvegardees.ndjson`) et rechargées
  automatiquement par le service `setup`.
- Chaque recherche est reliée à une alerte : l'alerte dit « le seuil est franchi », la recherche montre
  la ligne de log exacte. Exemples : `03 - SQLi dans l'URI` (SEC-01), `05 - Outil sqlmap`,
  `06 - Brute-force login` (SEC-02), `09 - IP attaquante`.
- **La carte « Origine des visiteurs »** place chaque requête grâce au filtre GeoIP de Fluent Bit :
  un pays inattendu se voit immédiatement.

**À dire (30 secondes) :** « Pendant l'Épreuve du feu, on voit le compteur monter, puis on ouvre la
recherche correspondante pour prouver l'attaque : l'adresse, l'URL, l'outil. »

---

## Fil de la démonstration (pendant le scénario)

1. Ouvrir « Vue Direction », plage **Last 15 minutes**. Montrer l'état normal : disponibilité
   verte, 0 requête malveillante.
2. Le scénario tourne depuis 06:30 (lancé par Gille-Christ) : rafraîchir, le compteur de requêtes
   malveillantes passe à l'orange puis au rouge, la courbe d'activité monte, la carte se remplit.
3. Ouvrir la recherche `03 - SQLi dans l'URI` puis `06 - Brute-force login` : montrer les lignes de
   log (IP 185.220.101.5, URL, user-agent `sqlmap`).
4. Phase « site lent » : le pourcentage du SLO baisse. Phase « panne » : la disponibilité passe à
   l'orange. Renvoyer à la Vue Exploitation (Jerry) pour le diagnostic technique.

**Avant de passer :** vérifier le réglage de la plage de temps et rafraîchir. Les objets ne
mémorisent pas la plage : elle revient à 15 minutes à l'ouverture dans un nouvel onglet.

---

## Questions probables, avec réponses

**Pourquoi le rouge commence-t-il à 95 % et non à 99 % ?**
Parce que 95 % de disponibilité correspond à 5 % d'erreurs serveur, soit exactement le seuil de
l'alerte INFRA-02. Entre 99,5 % et 95 %, le service est dégradé (orange) mais l'alerte n'est pas
encore déclenchée.

**La disponibilité affichait 99,1 % alors qu'INFRA-02 a mesuré 62 % d'erreurs. Qui a raison ?**
Les deux. INFRA-02 regarde les 5 dernières minutes, pendant la panne. La Vue Direction résume les
30 minutes de l'Épreuve du feu : les 300 erreurs de la panne pèsent peu sur environ 31 600 requêtes.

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

**Le compteur affichait 53, le rapport dit 55. Pourquoi ?**
Deux injections contenaient `1=1`, que la recherche en texte intégral découpe en deux mots. Le motif
est maintenant cherché dans le champ exact (`uri.keyword`) : 15 injections détectées sur 15 (§6).

**Quelle est la différence entre un tableau de bord et une recherche sauvegardée ?**
Le tableau de bord agrège (combien, quelle tendance). La recherche sauvegardée liste des
documents bruts (qui, quand, avec quoi) : c'est la preuve forensique après une alerte.

**Les points de la carte sont-ils de vrais visiteurs ?**
Non. Les conteneurs Docker ont des adresses privées, sans position. Le scénario envoie de vraies
adresses publiques dans l'en-tête `X-Forwarded-For`, que Nginx retient comme adresse du client : la
carte illustre la chaîne GeoIP, pas une vraie clientèle. Le fond de carte demande un accès Internet.

**Comment les tableaux de bord sont-ils reproductibles ?**
Ils sont exportés en NDJSON dans `dashboards/saved_objects/` et rechargés par le service `setup` à
chaque `docker compose up -d`. Contrainte : exporter ses modifications avant chaque `up`, sinon
`setup` les écrase par la version de Git.
