# Texte de la soutenance

**Comment s'en servir.** Ce texte se dit dans l'ordre, du début à la fin : chacun lit sa partie à voix haute
jusqu'à la savoir presque par cœur, puis la dit avec ses mots. Les repères entre crochets ne se disent pas :
**[Diapo N]** = passer à la diapositive N ; **[Démo]** = action à faire à l'écran. La dernière phrase de chaque
partie annonce l'orateur suivant : c'est elle qui fait l'enchaînement. Durée visée : 20 minutes.

---

## 00:00 · Précieux · diapositives 1 à 4 (2 minutes)

**[Diapo 1]** Bonjour. Nous sommes le groupe 5, et notre sujet est un moteur de logs et d'analyse de sécurité,
construit avec OpenSearch et Fluent Bit.

**[Diapo 2]** Le point de départ est simple. Une petite boutique en ligne a un site, une API et une base de
données. Comme beaucoup de PME, elle ne découvre ses incidents qu'après coup : les journaux sont dispersés,
personne ne les lit, et une attaque n'est remarquée que lorsque le site tombe. Notre mission était de
centraliser ces journaux, de les rendre interrogeables en quelques secondes, de les présenter à la direction
et à l'exploitation, et d'alerter automatiquement. Le tableau montre que chaque exigence de l'énoncé a sa
réponse, et le résultat se résume en un chiffre : pendant notre Épreuve du feu, cinq attaques ont déclenché
cinq alertes sur cinq.

**[Diapo 3]** Pourquoi OpenSearch ? Pour un besoin de sécurité, il faut pouvoir chercher dans le texte, par
exemple retrouver toutes les requêtes contenant « UNION SELECT », et compter les échecs de connexion par
adresse IP. Loki est plus léger mais mauvais sur ces deux points ; Elastic fait la même chose, mais une partie
de la sécurité et des alertes y est payante. OpenSearch fait tout ce que l'énoncé demande, sous licence libre.
Et Fluent Bit ne consomme que 21 mégaoctets de mémoire, contre environ un gigaoctet pour Logstash.

**[Diapo 4]** L'architecture tient dans un seul fichier Docker Compose : neuf services répartis en trois
réseaux. Les cibles d'un côté, la supervision de l'autre, et aucun réseau en commun : un attaquant qui
prendrait la main sur l'API ne verrait ni OpenSearch ni Internet. Tout démarre en trois commandes, en moins de
quatre minutes sur une machine neuve, et sans un seul clic de configuration : le dépôt Git fait foi.

*Pour que cette plateforme soit digne de confiance, il fallait d'abord la sécuriser. Marlyse.*

---

## 02:00 · Marlyse · diapositives 5 et 6 (1 minute 30)

**[Diapo 5]** Au démarrage, OpenSearch est livré avec une configuration de démonstration : des certificats
connus de tous et un compte « admin admin ». C'est exactement ce qu'un attaquant essaie en premier. Nous avons
tout remplacé : notre propre autorité de certification, cinq comptes définis un par un, des mots de passe forts
générés à l'installation, et aucun secret dans Git. La preuve est sur la capture : « admin admin » est refusé.
Tous les flux qui transportent des logs ou des identifiants sont chiffrés et vérifiés par notre certificat.

**[Diapo 6]** Deuxième principe : le moindre privilège. Chaque compte ne peut faire que son travail. Le
collecteur peut écrire des logs, mais ni les lire ni les supprimer : s'il était compromis, l'attaquant ne
pourrait pas effacer les preuves. L'analyste du SOC peut lire et chercher, mais rien modifier : nous l'avons
vérifié sur sept appels, la lecture passe, tout le reste est refusé. Et même les alertes ont leur propre compte.

*Une fois la plateforme fermée, il fallait l'alimenter. Kenneth.*

---

## 03:30 · Kenneth · diapositives 7 et 8 (3 minutes)

**[Diapo 7]** Notre cible est une boutique minimale mais complète : un serveur Nginx, une API en Python et une
base PostgreSQL. Elle a l'air vulnérable, mais ne l'est pas : les requêtes SQL sont paramétrées, si bien que
les quinze injections de l'Épreuve du feu apparaissent dans les logs sans jamais être exécutées.

Un log n'est utile que s'il est découpé en champs. Fluent Bit lit quatre sources : le journal de Nginx, celui
de l'API, les logs du système et les métriques de la machine. Chaque source a son index par jour, et des
modèles d'index fixent le type de chaque champ avant le premier log : un statut HTTP est un nombre, une
adresse IP est une adresse, une position est un point sur la carte. Sans ces modèles, une seule valeur mal
formée suffirait à rendre une alerte muette. Les adresses sont ensuite géolocalisées : 99,99 % des requêtes de
l'Épreuve du feu ont été placées sur la carte.

**[Diapo 8]** Ce pipeline nous a aussi appris quelque chose. Un jour, le tableau de bord a affiché un pic de
82 000 requêtes par minute, alors que nous n'en avions envoyé que 30 000. En comparant le fichier de logs et
l'index, nous avons compris : pendant le déni de service, la réponse d'OpenSearch à un gros lot dépassait le
tampon de lecture de Fluent Bit. Il croyait à un échec et renvoyait des logs déjà enregistrés. Avec un tampon
de 4 mégaoctets, 30 000 requêtes donnent exactement 30 000 documents, et une installation neuve l'a confirmé.

*Ces données servent d'abord à ceux qui exploitent le service. Jerry.*

---

## 06:30 · Jerry · diapositive 9 (2 minutes)

**[Démo]** *Gille-Christ lance `./scenario.sh --no-pause` maintenant, sans interrompre Jerry.*

**[Diapo 9]** La Vue Exploitation répond à une question : que se passe-t-il, et d'où ça vient ? Elle suit la
méthode RED : le débit, les erreurs et la durée des requêtes. **[Démo : passer sur la Vue Exploitation en
direct.]** Notre Épreuve du feu vient de démarrer : dans quelques secondes, la courbe du débit va monter.
Lors de notre répétition, elle a atteint 10 600 requêtes par minute. Le top 10 des adresses montre qu'elles
pèsent toutes autant : ce n'est pas une source, ce sont dix. Bloquer une adresse ne suffirait pas.

La latence se lit au 95e percentile, pas en moyenne : une moyenne de 40 millisecondes peut cacher 5 % de
clients qui attendent deux secondes. La ligne rouge est le seuil de l'alerte : on voit tout de suite s'il est
franchi. Enfin, les codes HTTP sont colorés par famille, pour qu'une panne apparaisse en rouge sans avoir à
lire la légende.

*La direction, elle, n'a pas besoin de tous ces détails. Klervie.*

---

## 08:30 · Klervie · diapositive 10 (1 minute 30)

**[Diapo 10]** La Vue Direction répond à une seule question : le service tient-il ses engagements ? Quatre
chiffres colorés, une courbe et une carte. Après notre Épreuve du feu, la disponibilité était de 99,1 % et le
respect de l'objectif de temps de réponse de 95,9 % : tous deux en orange, à cause de la panne et du site lent
que vous allez voir. Le compteur de requêtes malveillantes, lui, était au rouge.

Chaque seuil est justifié : le rouge à 95 % de disponibilité correspond exactement au seuil de l'alerte sur les
erreurs, si bien que le tableau ne contredit jamais une alerte. **[Démo : rafraîchir la Vue Direction ; si
l'injection est passée, ouvrir la recherche « 03 - SQLi dans l'URI ».]** Et quand un chiffre inquiète, une
recherche sauvegardée montre la ligne exacte : l'adresse, l'URL, l'outil utilisé.

*Ce que vous voyez bouger depuis quelques minutes, c'est notre Épreuve du feu. Gille-Christ.*

---

## 10:00 · Gille-Christ · diapositives 11 et 12 (3 minutes)

**[Diapo 11]** Notre script attaque notre propre infrastructure en cinq temps, une attaque par alerte : un
déni de service de 30 000 requêtes venant de dix adresses, une injection SQL avec l'outil sqlmap, une attaque
par force brute sur la page de connexion, un site ralenti en limitant le processeur de l'API, et enfin une
panne de l'API pendant une minute. **[Démo : montrer le terminal, la phase en cours.]** Le script ne touche
aucune machine extérieure, et il remet tout en état à la fin, même si on l'interrompt.

L'ordre n'est pas un hasard : le site lent et la panne viennent après le déni de service, sinon les 30 000
requêtes noieraient les erreurs sous le seuil.

**[Diapo 12]** Voici les cinq alertes de notre Épreuve du 25 novembre, reçues par mail. Les attaques rapides,
déni de service, injection et force brute, sont détectées en moins d'une minute. Le site lent et la panne sont
jugés sur cinq minutes : une lenteur doit durer pour mériter une alerte. Et aucune fausse alerte : le déni de
service n'a pas déclenché l'alerte d'injection.

*Recevoir une alerte ne suffit pas : encore faut-il qu'elle soit lue et suivie d'effet. Christ.*

---

## 13:00 · Christ · diapositives 13 et 14 (5 minutes, en direct)

**[Démo : ouvrir Mailpit et Discord.]** Les premières alertes de notre démonstration sont arrivées pendant les
présentations de Jerry et de Klervie. Chaque message donne la valeur mesurée et le seuil, par exemple le nombre
de requêtes par minute pour le déni de service : l'analyste sait tout de suite si c'est grave.

**[Diapo 13]** Le pire ennemi d'un centre de sécurité, c'est la fatigue d'alerte : une alerte qui sonne trop
souvent n'est plus lue. Nous avons donc réglé le bruit. Chaque alerte n'est envoyée qu'une fois, puis rappelée
au bout de dix minutes si le problème dure. La force brute est comptée par adresse IP : vingt échecs de vingt
utilisateurs, c'est un lundi matin ; vingt échecs d'une seule adresse, c'est une attaque. OpenSearch n'a pas de
clause de persistance comme Prometheus : nous l'avons reconstruite avec la fenêtre de la requête, la fréquence
du moniteur et cette limitation.

**[Diapo 14]** Une alerte ne sert à rien sans procédure. La nôtre tient en six étapes : recevoir, qualifier en
deux minutes grâce à la recherche sauvegardée, confirmer, bloquer l'adresse, vérifier le rétablissement, puis
tirer les leçons. C'est d'ailleurs un retour d'expérience qui nous a montré que deux injections sur quinze
échappaient à notre alerte, parce que « 1=1 » était découpé en deux mots. Depuis la correction, elle en détecte
quinze sur quinze.

**[Démo : attendre et commenter les dernières alertes.]** L'alerte de latence peut arriver jusqu'à cinq minutes
après le début du ralentissement, et celle de panne suit l'arrêt de l'API. *Si elles ne sont pas encore
arrivées : « elles arrivent au prochain passage du moniteur, toutes les cinq minutes ; la vidéo de notre
répétition les montre ».*

*Il nous reste à vous dire ce que ce projet nous a appris. Précieux.*

---

## 18:00 · Précieux · diapositives 15 à 17 (2 minutes)

**[Diapo 15]** Notre principale leçon tient en une phrase : la supervision doit elle-même être supervisée.
Nos trois défauts les plus importants n'ont pas été trouvés en relisant, mais en testant. Le pic impossible de
82 000 requêtes. Une variable du terminal qui réduisait notre déni de service à 24 requêtes. Et ce « 1=1 »
découpé en deux mots. Un tableau de bord peut afficher des chiffres faux sans qu'aucune alerte ne sonne : il
faut comparer ce qui est émis et ce qui est enregistré.

**[Diapo 16]** Pour passer en production, nous ajouterions trois nœuds avec réplication, une politique de
rétention des index, un coffre-fort pour les secrets, un blocage automatique des attaquants, la détection
d'anomalies et un agent de collecte par serveur. Nous ne les avons pas réalisés dans le laboratoire : ce sont
des recommandations, pas des fonctionnalités.

**[Diapo 17]** Tout ce que vous avez vu est dans notre dépôt Git et se rejoue en trois commandes. Merci de
votre attention : nous sommes prêts pour vos questions.

---

## Si la démonstration échoue

Ne pas improviser une réparation devant le jury. Dire : « Nous passons sur l'enregistrement de notre
répétition », lancer la vidéo de secours (sur la clé USB), et continuer le texte normalement : il décrit les
mêmes étapes.
