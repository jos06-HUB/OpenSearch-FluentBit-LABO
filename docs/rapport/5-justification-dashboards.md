# 5. Justification des dashboards (RED, USE, SLO)

**Rédacteurs : MEDJA Jerry (Vue Exploitation, exports) · AKIBODE Klervie (Vue Direction)** · 3 pages

## 5.1 Deux tableaux de bord, deux décisions à prendre

Les deux tableaux de bord servent deux publics qui ne prennent pas les mêmes décisions. La
**Vue Direction** répond à une question de pilotage : le service est-il disponible, tient-il ses
engagements, est-il attaqué ? Un membre de la direction doit comprendre l'état du service en
moins de dix secondes. La **Vue Exploitation** répond à une question de diagnostic : que se
passe-t-il, depuis quelle adresse, et faut-il agir ? Elle doit permettre d'isoler une attaque en
moins de trente secondes. Les deux vues lisent le même index (`logs-nginx-*`, champ de temps
`@timestamp`) : un chiffre de la Direction ne peut pas contredire une courbe de l'Exploitation.

## 5.2 Méthode et règles de conception

- **RED** (Rate, Errors, Duration) pour le trafic HTTP : débit, taux d'erreur et latence suffisent à
  qualifier la santé d'un service web, dans l'ordre où un technicien se pose ces questions.
- **USE** (Utilization, Saturation, Errors) pour l'hôte, à partir de l'index `metrics-*`.
- **SLO** pour la Direction : 99 % des requêtes en moins de 500 ms, disponibilité d'au moins 99,5 %.

Quatre règles ont guidé la construction : chaque panneau répond à une question qui change une
décision ; chaque panneau affiche son unité ; les seuils visuels sont **alignés** sur ceux des
alertes du §6 (un tableau de bord ne doit jamais afficher du vert pendant qu'une alerte est
déclenchée) ; les filtres sont partagés, si bien que cliquer une IP du top 10 filtre toute la vue.

## 5.3 Vue Exploitation

| Panneau | Question posée | Indicateur | Seuil et alerte | Décision |
|---|---|---|---|---|
| Débit de requêtes | Le trafic est-il normal ? | `count(*)` par minute | > 2 000 / min, INFRA-01 | qualifier un pic, filtrer par IP et URL |
| Codes HTTP dans le temps | Le service répond-il ? | `count(*)` par `status`, coloré par classe | > 5 % de 5xx sur 5 min, INFRA-02 | identifier l'URL en cause |
| Latence p50, p95, p99 | Est-ce lent ? | `percentiles` de `request_time`, ligne de seuil à 1 s | p95 > 1 s sur 5 min, INFRA-03 | séparer réseau et applicatif (`upstream_response_time`) |
| Top 10 IP sources | Qui appelle ? | `terms` sur `client_ip` | > 20 échecs de connexion / min / IP, SEC-02 | bloquer ou investiguer |
| Top 10 URL en erreur | Qu'est-ce qui casse ? | `terms` sur `uri.keyword`, `status >= 400` | corrélé à INFRA-02 et SEC-02 | corriger ou revenir en arrière |
| Top User-Agents | Avec quel outil ? | `terms` sur `user_agent.keyword` | `sqlmap`, `nikto`, `nmap`, SEC-01 | qualifier, conserver les preuves |
| Requêtes suspectes | Est-ce une attaque ? | motifs SEC-01 (`UNION`, `SELECT`, `1=1`, `SLEEP`) et `sqlmap` | ≥ 5 / min, SEC-01 | isoler le flux, horodater |
| Derniers logs d'erreur | Que s'est-il passé ? | recherche `status:[400 TO 599]` | tout franchissement | lire la requête brute |
| Top 10 pays, carte des sources suspectes | D'où viennent les attaques ? | GeoIP : `client_geo.country_name`, `client_geo.location` | lecture qualitative | préparer un blocage géographique |
| CPU et RAM de l'hôte | La machine tient-elle ? | USE : `cpu_p` et `mem_p` (RAM réellement utilisée, comme `free`) | repère visuel à 100 % | redimensionner ou délester |

**Le débit est une courbe, pas un chiffre** : une moyenne horaire masque une rafale de trente mille
requêtes ; un plateau signale une charge, une pointe verticale une attaque. **La latence se lit en
p95** : une moyenne de 40 ms peut cacher 5 % de requêtes à deux secondes, et le p95 est aussi la
mesure d'INFRA-03, dont la ligne rouge à 1 s est tracée sur le panneau. **Le top des URL en erreur
inclut les 4xx** : limité aux 5xx, il resterait vide pendant un brute-force (401) ou un scan (404).
**Les codes HTTP sont colorés par classe** (2xx vert, 3xx bleu, 4xx orange, 5xx rouge) pour qu'une
panne se voie sans lire la légende.

Les captures ont été prises pendant l'Épreuve du feu complète (31 416 requêtes, six phases). Pendant
le déni de service (figure 1), le débit monte à 10 600 requêtes par minute et le top des IP montre dix
sources à 3 000 requêtes chacune : un DoS réparti, qu'un blocage d'adresse unique n'arrêterait pas.
Pendant le site lent, le p95 franchit la ligne rouge et atteint 12 s, le délai d'abandon du client,
sans aucun 5xx : le site est lent, pas en panne, et seule la latence le montre. Pendant la panne de
l'API (figure 2), les 502 et 504 apparaissent en rouge.

![Figure 1. Vue Exploitation pendant l'Épreuve du feu : débit, latence, codes HTTP, top des IP](../captures/jerry-exploitation-01-dos.png)

![Figure 2. Codes HTTP pendant la panne de l'API : 502 et 504 en rouge](../captures/jerry-exploitation-03-panne.png)

## 5.4 Vue Direction

| Panneau | Ce qu'il mesure | Vert | Orange | Rouge |
|---|---|---|---|---|
| Disponibilité du service | requêtes sans erreur 5xx | ≥ 99,5 % | 95 à 99,5 % | < 95 % |
| Respect du SLO | requêtes servies en moins de 500 ms | ≥ 99 % | 95 à 99 % | < 95 % |
| Requêtes malveillantes | motifs SEC-01 et SEC-02 | 0 | 1 à 9 | ≥ 10 |
| Requêtes reçues, activité, origine des visiteurs | volume, courbe, carte GeoIP | sans seuil | | |

Le rouge à 95 % de disponibilité correspond au seuil de 5 % d'erreurs d'INFRA-02 : le tableau ne
contredit jamais une alerte. Les pourcentages sont calculés sur toute la période affichée, pour
qu'une seule minute dégradée ne fasse pas passer un chiffre au rouge, et chaque libellé rappelle
cette période. Le compteur réutilise exactement les requêtes de SEC-01 et SEC-02 ; il compte des
**requêtes**, pas des incidents, pour ne pas surévaluer la gravité devant un lecteur non technique.

![Figure 3. Vue Direction juste après l'Épreuve du feu du 25/11](../captures/klervie-vue-direction-v2.png)

Sur les trente minutes de l'Épreuve du 25/11 (figure 3) : 31 629 requêtes, une disponibilité de
**99,1 %** et un SLO de **95,9 %**, tous deux en orange, et 53 requêtes malveillantes en rouge (55
depuis la correction du motif `1=1`, §6.6). Chaque couleur s'explique : la panne fait descendre la
disponibilité, le site lent fait sortir le SLO du vert. Avant le scénario, le tableau affichait 100 %
et aucune requête malveillante. Les 99,1 % ne contredisent pas les 62 % d'erreurs mesurés par
INFRA-02 : le tableau couvre trente minutes, le moniteur les cinq dernières. L'alerte réagit vite ;
la Vue Direction résume la période.

## 5.5 Un défaut trouvé grâce au tableau de bord

Lors d'une première exécution, le débit affichait 82 000 requêtes par minute pour 30 000 envoyées.
En comparant le fichier de logs Nginx (36 950 lignes) et l'index (103 554 documents), Jerry a constaté
que chaque requête était indexée en moyenne 2,8 fois : Fluent Bit renvoyait à tort les gros lots du
déni de service (§4.5). Après correction du tampon, le scénario complet donne 31 417 documents pour
31 416 requêtes, l'écart venant d'une requête manuelle hors scénario, et un pic de 10 600 requêtes par
minute. Leçon : comparer le volume émis et le volume indexé, car un tableau de bord peut afficher des
chiffres faux sans qu'aucune alerte ne se déclenche.

## 5.6 Limites assumées

1. **Le panneau USE est partiel** : CPU et RAM seulement. Le disque et le réseau arrivent dans
   `metrics-*` mais ne sont pas affichés, faute d'un seuil défini pour les lire.
2. **Le fond de carte demande Internet** (service de cartes d'OpenSearch). Sans accès, les points
   restent placés, sans fond. Les positions viennent d'IP publiques simulées (`X-Forwarded-For`) :
   elles illustrent la chaîne GeoIP, pas une vraie clientèle.
3. **Les alertes n'ont pas de panneau dédié** : leur état se consulte dans le plugin Alerting.

Les tableaux de bord sont exportés en NDJSON (`dashboards/saved_objects/`) et rechargés par le service
`setup` à chaque `docker compose up -d` : après un `down -v`, ils reviennent sans intervention. Seule
contrainte : exporter ses modifications avant chaque `up`, car `setup` écrase Dashboards par la
version de Git.
