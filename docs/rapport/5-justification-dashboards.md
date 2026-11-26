# 5. Justification des dashboards (RED, USE, SLO)

**Rédacteurs : MEDJA Jerry (Vue Exploitation, exports) · AKIBODE Klervie (Vue Direction)** · 3 pages

## 5.1 Deux tableaux de bord, deux décisions à prendre

Le cahier des charges impose deux tableaux de bord. Ce ne sont pas deux versions du même
écran : ils servent deux publics qui ne prennent pas les mêmes décisions.

La **Vue Direction** répond à une question de pilotage : le service est-il disponible, tient-il
ses engagements, et combien de requêtes malveillantes ont été détectées sur la période ? Elle contient
quatre gros chiffres avec des seuils vert, orange et rouge, une courbe d'activité, et aucune requête technique.
Un membre de la direction doit comprendre l'état du service en moins de dix secondes.

La **Vue Exploitation** répond à une question de diagnostic : que se passe-t-il maintenant,
sur quel service, depuis quelle adresse, et faut-il agir ? Elle est dense, filtrable par
`status`, `client_ip` et `uri`, et doit permettre d'isoler une attaque en moins de trente
secondes pendant l'Épreuve du feu.

Les deux vues lisent le même index, `logs-nginx-*`, dont le champ de temps est `@timestamp`.
Elles partagent donc une seule vérité : un chiffre affiché côté Direction ne peut pas
contredire une courbe côté Exploitation.

## 5.2 Méthode et règles de conception

Trois méthodes structurent les panneaux.

1. **RED** (Rate, Errors, Duration) pour tout ce qui est HTTP. Le débit, le taux d'erreur et
   la latence suffisent à qualifier la santé d'un service web, et ce sont les trois questions
   qu'un technicien se pose dans cet ordre pendant un incident.
2. **USE** (Utilization, Saturation, Errors) pour les hôtes. Ces indicateurs viennent des
   métriques système, pas des journaux d'accès : ils sont lus dans l'index `metrics-*`
   (CPU, RAM, disque, réseau).
3. **SLO** pour la Vue Direction. Deux engagements sont retenus : 99 % des requêtes servies
   en moins de 500 ms, et une disponibilité supérieure ou égale à 99,5 %.

Quatre règles ont guidé la construction.

1. Chaque panneau répond à une question opérationnelle précise. Un graphique qui ne change
   aucune décision est supprimé.
2. Chaque panneau affiche son unité. La fenêtre de temps est celle du sélecteur, commun à tout le
   tableau de bord ; la Vue Direction la rappelle en plus dans le titre de chaque chiffre.
3. Les seuils visuels sont **alignés** sur ceux des moniteurs d'alerte du §6 chaque fois qu'un
   moniteur existe (par exemple le rouge à 95 % de disponibilité, qui correspond à INFRA-02). Un
   dashboard ne doit jamais afficher du vert pendant qu'une alerte critique est déclenchée.
   Quand aucun moniteur n'existe, le seuil est une valeur de travail, signalée comme telle.
4. Les filtres sont partagés entre les panneaux : sélectionner une adresse IP dans le top 10
   filtre immédiatement la courbe de débit et les codes HTTP de cette adresse.

## 5.3 Vue Exploitation, panneau par panneau

Le tableau ci-dessous reprend les indicateurs du document `dashboards/indicateurs.md`, avec
la question posée et l'action attendue. Dix panneaux reposent sur `logs-nginx-*` (dont la
carte, grâce au filtre GeoIP) ; le panneau CPU et RAM repose sur `metrics-*`.

| Panneau | Question posée | Indicateur et requête | Seuil et alerte | Décision |
|---|---|---|---|---|
| Débit de requêtes | Le trafic est-il normal ? | `count(*)` par minute (`date_histogram` sur `@timestamp`) | plus de 2 000 par minute, INFRA-01 | qualifier un pic, puis filtrer par IP et par URL |
| Codes HTTP dans le temps | Le service répond-il correctement ? | `count(*)` ventilé par `status` | plus de 5 % de 5xx sur 5 minutes, INFRA-02 | identifier l'URL et le service en cause |
| Latence p50, p95, p99 | Est-ce lent ? | `percentiles` sur `request_time`, avec une ligne de seuil à 1 s | p95 supérieur à 1 s sur 5 minutes, INFRA-03 | comparer à `upstream_response_time` pour séparer réseau et applicatif |
| Top 10 IP sources | Qui appelle ? | `terms` sur `client_ip` | plus de 20 échecs de connexion par minute et par IP, SEC-02 | bloquer l'adresse ou ouvrir une investigation |
| Top 10 URL en erreur | Qu'est-ce qui casse ? | `terms` sur `uri.keyword`, filtré sur `status >= 400` | corrélé à INFRA-02 (5xx) et SEC-02 (401) | corriger la route ou revenir en arrière |
| Top User-Agents | Avec quel outil ? | `terms` sur `user_agent.keyword` | présence de `sqlmap`, `nikto`, `nmap`, SEC-01 | qualifier l'attaque et conserver les preuves |
| Requêtes suspectes | Est-ce une attaque ? | filtre `uri` sur `UNION`, `SELECT`, `1=1`, `SLEEP`, `information_schema`, et `user_agent` sur `sqlmap` | au moins 5 par minute, SEC-01 | isoler le flux, alerter, garder l'horodatage |
| Derniers logs d'erreur | Que s'est-il passé exactement ? | recherche sauvegardée `status:[400 TO 599]`, triée par date décroissante | tout franchissement d'alerte | lire la requête brute, puis ouvrir Discover pour l'analyse |
| Top 10 pays sources | D'où vient le trafic ? | `terms` sur `client_geo.country_name` | pas d'alerte, lecture qualitative | repérer un pays inhabituel avant de filtrer |
| Carte des sources suspectes | D'où viennent les attaques ? | `geohash` sur `client_geo.location` (`geo_point`), filtré sur les motifs SEC-01 et SEC-02 | pas d'alerte, lecture qualitative | situer l'origine et préparer le blocage géographique |
| CPU et RAM de l'hôte | La machine tient-elle ? | USE sur `metrics-*` : `cpu_p` et `mem_p` (RAM réellement utilisée, calculée comme `free` par un filtre Lua de Fluent Bit) | pas d'alerte à ce stade ; repère visuel à 100 % | décider d'un redimensionnement ou d'un arrêt de service |

Cinq choix méritent une justification explicite.

**Le débit est une courbe, pas un chiffre.** Un nombre moyen sur une heure masque une rafale
de trente mille requêtes en trente secondes. La forme du pic est l'information utile : un
plateau correspond à une charge, une pointe verticale à une attaque.

**La latence se lit en p95, pas en moyenne.** Une moyenne de 40 ms peut cacher 5 % de requêtes
à deux secondes, et ce sont précisément ces requêtes qui font expirer les paniers et perdre
des clients. Le p95 est aussi la mesure de l'alerte INFRA-03 (p95 supérieur à 1 s sur 5 minutes) : le panneau
et l'alerte parlent donc le même langage. Le SLO se mesure différemment (99 % des requêtes en
moins de 500 ms) et s'affiche dans la Vue Direction.

**Le top des URL en erreur inclut les 4xx.** Limité aux erreurs 5xx, il resterait vide pendant
un brute-force (réponses 401) ou un scan de fichiers (404), alors que ce sont précisément les
attaques à qualifier. L'alerte INFRA-02 reste, elle, calculée sur les seules erreurs 5xx.

**La latence porte son seuil.** La ligne rouge à 1 s est celle de l'alerte INFRA-03 : on voit
d'un coup d'œil si le p95 franchit le garde-fou, sans lire l'axe. La légende nomme le champ
mesuré (`request_time`) et le percentile.

**Le top des IP est un panneau d'action.** C'est le seul endroit où l'exploitant passe de la
constatation à la décision immédiate : bloquer une adresse, ou constater qu'un partenaire
légitime génère un volume inhabituel.

**Lisibilité.** Les codes HTTP sont colorés par classe, pour qu'une erreur se voie sans lire la
légende : 2xx en vert, 3xx en bleu, 4xx en orange, 5xx en rouge. Chaque axe porte son unité
(requêtes, erreurs, secondes, pourcentage), l'axe du temps indique la granularité (« une valeur
par minute »), et la légende de la latence nomme le champ mesuré (`request_time`) et le
percentile (50, 95, 99).

Les captures ci-dessous ont été prises pendant l'**Épreuve du feu complète** (`./scenario.sh --no-pause`,
6 phases, 31 416 requêtes envoyées), avec Fluent Bit corrigé (voir plus bas). Chacune montre le moment
où un panneau fait son travail.

**1. Le déni de service (phase 1).** Un pic net de 10 600 requêtes par minute, des codes 200 presque
exclusifs, et un top 10 des IP où dix sources simulées pèsent chacune 3 000 requêtes : le profil d'un
DoS réparti, lisible en moins de dix secondes.

![Débit, codes HTTP et top des IP pendant le DoS](../captures/jerry-exploitation-01-dos.png)

**2. Le site lent (phase 4).** Le p95 de `request_time` franchit la ligne rouge à 1 s vers 10 h 15 et
monte jusqu'à 12 s, le délai maximal des requêtes du scénario. Pendant ce temps aucun code 5xx n'apparaît :
les requêtes aboutissent (200) ou sont abandonnées par le client après 12 s (code 499, 590 sur 1 044). Le site
est lent, pas en panne, et seule la courbe de latence le montre, ce qui justifie sa place en tête de vue.

![Latence p50, p95 et p99 au-dessus du seuil de 1 s](../captures/jerry-exploitation-02-latence.png)

**3. La panne de l'API (phase 5).** Les codes 502 et 504, en rouge, apparaissent sur « Codes HTTP dans le
temps » pendant les 60 secondes d'arrêt, avec environ 100 requêtes par minute. C'est la raison de la
couleur par classe : l'erreur se voit sans lire la légende.

![Codes HTTP, avec les 502 et 504 en rouge pendant la panne](../captures/jerry-exploitation-03-panne.png)

**4. La vue complète à la fin du scénario.** Le haut de page (le débit, la latence, les codes HTTP et le top
des IP) est celui de la première capture ; le milieu, les URL en erreur, les User-Agents (dont `curl/8.5.0
latence-INFRA03`, la signature du scénario) et les requêtes suspectes ; en bas, le CPU et la RAM de
l'hôte, la carte des sources suspectes, le top des pays et les derniers logs d'erreur.

![Vue Exploitation, milieu de page](../captures/jerry-exploitation-04-vue-milieu.png)

![Vue Exploitation, bas de page](../captures/jerry-exploitation-05-vue-bas.png)

**Un défaut trouvé grâce à ce tableau de bord.** Lors d'une première exécution, le pic affichait
82 000 requêtes par minute pour 30 000 envoyées. En comparant le fichier de logs Nginx (36 950 lignes) et
l'index (103 554 documents), on a constaté que chaque requête était indexée en moyenne 2,8 fois :
pendant le DoS, la réponse d'OpenSearch à un envoi groupé dépassait le tampon de lecture de Fluent Bit
(`buffer_size: 512KB`, message « cannot increase buffer » dans ses logs). Fluent Bit croyait l'envoi
échoué et renvoyait des lots déjà indexés. Le tampon a été porté à 4 Mo (PR #32, Précieux).

| | Avant la correction | Après la correction |
|---|---|---|
| Requêtes réelles | 36 950 lignes Nginx | 31 416 (scénario complet) |
| Documents indexés | 103 554 | 31 417 |
| Pic de « Requêtes par minute » | 82 000 | 10 600 |

L'écart d'un document après correction (31 417 pour 31 416) ne vient pas de `/health`, que Nginx ne journalise pas.
Il vient de requêtes manuelles faites depuis l'hôte (adresse 172.21.0.1), hors scénario : à une ou deux lignes près, chaque
requête est indexée une seule fois. Les captures de ce paragraphe viennent de la seconde exécution. Leçon pour un SOC : comparer le nombre d'événements émis et
le nombre d'événements indexés, car un tableau de bord peut afficher des volumes faux sans qu'aucune alerte ne se déclenche.

## 5.4 Vue Direction

La Vue Direction s'adresse à un lecteur non technique : elle répond à la seule question « le
service tient-il ses engagements ? ». Elle ne contient que six panneaux, des gros chiffres
colorés, une courbe d'activité et une carte, sans aucune requête visible. Chaque libellé précise la
période affichée, pour qu'un chiffre ne soit jamais lu sans sa fenêtre de temps.

| Panneau | Ce qu'il mesure | Vert | Orange | Rouge |
|---|---|---|---|---|
| Disponibilité du service | part des requêtes sans erreur 5xx | 99,5 % ou plus | de 95 % à 99,5 % | moins de 95 % |
| Respect du SLO | part des requêtes servies en moins de 500 ms | 99 % ou plus | de 95 % à 99 % | moins de 95 % |
| Requêtes malveillantes détectées | requêtes correspondant aux motifs SEC-01 et SEC-02 | 0 | de 1 à 9 | 10 ou plus |
| Requêtes reçues | volume de trafic sur la période | sans seuil | sans seuil | sans seuil |
| Activité du service | requêtes dans le temps | courbe | courbe | courbe |
| Origine des visiteurs | position géographique des requêtes (GeoIP) | carte | carte | carte |

Les seuils de disponibilité et de SLO reprennent les objectifs du projet (99,5 % et 99 %). Le
passage au rouge à 95 % de disponibilité n'est pas arbitraire : il correspond au seuil de 5 %
d'erreurs serveur de l'alerte INFRA-02, de sorte que le tableau de bord ne contredit jamais une
alerte. Le compteur affiche des requêtes, pas des incidents : après l'Épreuve du feu, il montre
plusieurs dizaines de requêtes malveillantes (55 lors de l'Épreuve du feu du 25/11) pour deux attaques, chacune signalée par une seule
alerte (SEC-01 et SEC-02). Toute requête malveillante le fait passer à l'orange, et dix ou
plus au rouge.

Le panneau des requêtes malveillantes réutilise exactement la requête du moniteur SEC-01 (motifs
d'injection SQL et outil sqlmap), complétée par les échecs de connexion de SEC-02 (`/login`
en 401). Les deux pourcentages sont calculés par un rapport de filtres sur l'ensemble de la
période, et non sur le dernier intervalle, afin d'éviter qu'un chiffre isolé ne s'affiche en
rouge pour une seule minute dégradée.

![Vue Direction](../captures/klervie-vue-direction-v2.png)

La capture a été prise juste après l'Épreuve du feu du 25 novembre (trente dernières minutes) :
31 629 requêtes reçues, **53 requêtes malveillantes** (rouge ; 55 depuis la correction du motif
`1=1`, voir §6.6), une disponibilité de **99,1 %**
et un respect du SLO de **95,9 %**, tous deux en orange. Chaque couleur s'explique par un
événement réel : les 300 erreurs 5xx de la panne de l'API font descendre la disponibilité sous
99,5 %, les requêtes du « site lent » font sortir le SLO de la zone verte. Avant le scénario,
le même tableau affichait 100 % de disponibilité et aucune requête malveillante.

La disponibilité à 99,1 % ne contredit pas l'alerte INFRA-02, qui a mesuré 62 % d'erreurs : le
tableau couvre trente minutes, le moniteur les cinq dernières. C'est précisément le rôle des
deux outils : l'alerte réagit vite sur une fenêtre courte, la Vue Direction résume la période.

La carte « Origine des visiteurs » répond à une question de direction : d'où vient notre
trafic, et un pays inattendu apparaît-il ? Elle s'appuie sur le champ `client_geo.location`
alimenté par le filtre GeoIP de Fluent Bit, et compte toutes les requêtes, pas seulement les
suspectes (la carte des sources suspectes est dans la Vue Exploitation). Chaque point est un
groupe de visiteurs d'une même zone ; sa couleur indique le volume.

## 5.5 Première preuve d'exécution

La chaîne de collecte est en place depuis le 22 novembre 2026 ; la capture ci-dessous a été prise le 23 novembre. Fluent Bit lit `access.json`,
applique le parser JSON et écrit dans l'index `logs-nginx-2026.11.23`. Le premier panneau,
« Codes HTTP dans le temps », a été créé sur l'index pattern `logs-nginx-*` avec `@timestamp`
comme champ de temps.

![Codes HTTP dans le temps](../captures/jerry-dashboard-codes-http.png)

La capture montre deux séries, les codes 200 et 405, sur la dernière heure, avec un
regroupement automatique à la minute. Chaque pic correspond à une rafale envoyée par
`scripts/traffic.sh` : le panneau montre exactement le comportement attendu d'une courbe de
débit lors d'une montée en charge. Les codes
405 proviennent de requêtes `GET` envoyées sur `/login`, qui n'accepte que `POST`.

Deux vérifications accompagnent cette capture.

1. Le mapping de l'index a été contrôlé : `client_ip` en `ip`, `status` en `integer`,
   `request_time` en `float`, `uri` en `text` avec sous-champ `keyword`. Les agrégations du
   panneau sont donc possibles sans conversion de type.
2. Les documents sont bien séparés en champs exploitables, et non stockés en texte brut. La
   preuve est visible dans Discover, avec 59 documents et les champs `client_ip`, `method`,
   `uri`, `status` et `request_time` affichés individuellement.

Le panneau et l'index pattern sont des objets sauvegardés exportés dans
`dashboards/saved_objects/vue-exploitation.ndjson`, avec leurs références croisées. Ils
peuvent donc être versionnés et rechargés, ce qui répond au critère de reproductibilité : le
service `setup` les recharge à chaque `docker compose up -d`.

## 5.6 Limites assumées à ce stade

1. **Le panneau USE est partiel.** Il montre le CPU et la RAM de l'hôte. Le disque et le réseau
   arrivent bien dans `metrics-*` (balises `metrics.disk` et `metrics.netif`) mais ne sont pas
   encore affichés, faute d'un seuil défini pour les lire.
2. **Le fond de carte dépend d'un service externe.** Les deux cartes (sources suspectes en Vue
   Exploitation, visiteurs en Vue Direction) prennent leur fond dans le service de cartes
   d'OpenSearch (Internet requis). Sans accès, les points restent placés d'après la GeoIP, mais
   sans fond ; le top 10 des pays de la Vue Exploitation donne alors la lecture par pays. Les
   positions viennent d'IP publiques simulées (`X-Forwarded-For`) : elles illustrent la chaîne
   GeoIP, pas une vraie clientèle.
3. **Les alertes n'ont pas de panneau dédié.** Les seuils sont rappelés dans les titres et dans
   la ligne de seuil de la latence, mais l'état des moniteurs se consulte dans le plugin Alerting.

Le rechargement automatique est en place depuis le service `setup` : après un
`docker compose down -v` puis `docker compose up -d`, les tableaux de bord reviennent sans
intervention. Seule contrainte : exporter ses modifications en NDJSON avant chaque `up`, car
`setup` écrase l'état de Dashboards par la version de Git.
