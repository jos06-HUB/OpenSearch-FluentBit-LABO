# Slides de Christ : alertes et protocole d'incident

**Créneau :** 10:00 à 18:00 (Épreuve du feu : scénario, détection, alerte reçue, analyse), avec Gille-Christ.
**Durée visée pour cette partie :** environ 2 minutes, pendant que le scénario tourne.
**Rappel :** les questions de M. ODJO sont individuelles. Chaque membre doit pouvoir expliquer
les cinq alertes, pas seulement les siennes.

---

## Slide 1 : Cinq alertes, cinq attaques, cinq notifications

**Idée :** chaque attaque du scénario est détectée par **une** alerte, et une seule.

![Les cinq alertes reçues dans Mailpit](../captures/christ-mailpit-5-alertes.png)

| Alerte | Attaque | Seuil | Mesuré le 25/11 | Délai |
|---|---|---|---|---|
| INFRA-01 | Déni de service | > 2 000 req/min | 3 278 req/min | < 1 min |
| SEC-01 | Injection SQL | ≥ 5 motifs / min | 13 (15 depuis la correction `1=1`) | 55 s |
| SEC-02 | Brute-force | > 20 échecs / min / IP | 40 échecs, 185.220.101.5 | 23 s |
| INFRA-03 | Site lent | p95 > 1 s sur 5 min | p95 = 12 s | passage suivant |
| INFRA-02 | Panne de l'API | > 5 % de 5xx sur 5 min | 62 % (300 sur 486) | ~1 min |

**Le chiffre à retenir : 5 alertes sur 5, et aucune fausse alerte.** Le DoS n'a pas déclenché
SEC-01, le site lent n'a pas déclenché INFRA-02.

**À dire (40 secondes) :** « Chaque message donne la valeur mesurée et le seuil : l'analyste sait tout de
suite si c'est grave. Les attaques rapides sont vues en moins d'une minute ; la latence et les erreurs
sont jugées sur cinq minutes, pour ne pas réveiller l'astreinte pour une seule requête lente. »

---

## Slide 2 : Une alerte qui sonne trop souvent n'est plus lue

**Idée :** le réglage anti-bruit fait partie de l'alerte, au même titre que le seuil.

![L'alerte reçue sur Discord](../captures/gille-05-alerte-discord.png)

- **Throttling de 10 minutes** sur chaque action : une attaque de plusieurs minutes donne **une**
  notification, puis un rappel si elle dure.
- **SEC-02 agrégée par IP** : 20 échecs venant de 20 utilisateurs, c'est un lundi matin ; 20 échecs
  venant d'**une** adresse, c'est un brute-force.
- **Un ratio, pas un nombre** pour INFRA-02 : 5 % d'erreurs, que le service reçoive 100 ou 10 000 requêtes.
- **Pas de clause `for:`** dans OpenSearch (contrairement à Prometheus) : la persistance vient de la
  fenêtre de la requête, de la fréquence du moniteur et du throttling.

**Le chiffre à retenir : chaque alerte envoyée une seule fois par canal**, alors que les conditions
sont restées vraies plusieurs minutes.

**À dire (40 secondes) :** « Le pire ennemi d'un SOC, c'est la fatigue d'alerte. Nous avons mesuré l'effet
du throttling pendant l'Épreuve du feu : un message au début de l'attaque, pas un par minute. »

---

## Slide 3 : De la notification à la réaction

**Idée :** une alerte ne sert à rien sans procédure. Le protocole tient en six étapes.

1. **Réception** : mail (Mailpit) et Discord, avec l'ID, la sévérité, la valeur et le seuil.
2. **Qualification (2 minutes au plus)** : ouvrir la recherche sauvegardée liée (`03 - SQLi`,
   `06 - Brute-force login`, `02 - Erreurs 5xx`) : IP, URL, outil, heure.
3. **Confirmation** : écarter une cause légitime (déploiement, test de charge).
4. **Confinement** : bloquer l'IP source, limiter le débit sur `/login`.
5. **Rétablissement** : le volume redescend dans la Vue Exploitation, plus de notification.
6. **Post-mortem** : chronologie et ajustement des seuils (§7).

**Le chiffre à retenir : 15 injections sur 15** depuis la correction du motif `1=1`. Avant, l'alerte
sonnait quand même, mais 2 injections passaient inaperçues : c'est le post-mortem qui l'a montré.

**À dire (40 secondes) :** « L'alerte dit qu'un seuil est franchi ; la recherche sauvegardée montre la ligne
de log qui le prouve. Et chaque Épreuve du feu nous a appris quelque chose sur nos propres alertes. »

---

## Fil de la démonstration (pendant le scénario)

1. Avant 06:30 : ouvrir **Mailpit** (`http://localhost:8025`) et le salon **Discord** côte à côte,
   et la page **Alerting** d'OpenSearch Dashboards (5 moniteurs actifs).
2. Le scénario tourne depuis **06:30** : INFRA-01, SEC-01 et SEC-02 sont déjà arrivées pendant les parties de
   Jerry et de Klervie. Les montrer dans Mailpit et sur Discord, lire les valeurs, puis ouvrir l'IP
   185.220.101.5 dans la recherche `09 - IP attaquante`.
4. **Phases 4 et 5, en direct** : INFRA-03 peut arriver jusqu'à 5 minutes après le début du site lent
   (fréquence de 5 minutes) : le dire avant, pour ne pas laisser un silence. INFRA-02 suit la panne.
5. Conclure dans Alerting : 5 alertes, chacune une seule fois.

**Avant de passer :** vérifier que les moniteurs sont actifs (`docker compose run --rm setup` les recharge)
et que le webhook Discord est bien dans le `.env` du PC de démonstration.

---

## Questions probables, avec réponses

**Pourquoi 2 000 requêtes par minute ?**
Le trafic normal est de 120 requêtes par minute : le seuil est 16 fois plus haut, donc jamais atteint
en temps normal, et le DoS le dépasse de 1,6 à 3,8 fois.

**Pourquoi INFRA-03 arrive-t-elle si tard ?**
Le moniteur s'exécute toutes les 5 minutes sur une fenêtre de 5 minutes : une lenteur doit durer pour
mériter une alerte. Le prix est un délai pouvant atteindre 5 minutes, accepté pour une sévérité moyenne.

**Pourquoi le p95 mesuré vaut-il exactement 12 s ?**
Le scénario abandonne ses requêtes au bout de 12 s (code 499). Le p95 réel était plus élevé : 12 s est
un plancher. L'alerte reste juste puisque le seuil est à 1 s.

**Que se passe-t-il si Discord est indisponible ?**
Le mail part quand même : sur l'installation neuve, sans Discord configuré, les alertes sont arrivées par
mail et sont restées à l'état normal. Chaque canal est indépendant.

**Pourquoi ne pas bloquer l'attaquant automatiquement ?**
C'est notre première recommandation pour la production (§8) : relier SEC-01 et SEC-02 à un blocage
(`fail2ban`, liste noire Nginx). Dans le laboratoire, la décision reste humaine pour éviter de bloquer un
client légitime sur un faux positif.

**Comment les alertes sont-elles versionnées ?**
Chaque moniteur est un fichier JSON dans `alerting/monitors/`, chargé par le service `setup` à chaque
`docker compose up -d` : « Monitoring as Code », relu en Pull Request comme le reste du code.

**Pourquoi Mustache ne peut-il pas arrondir la latence ?**
C'est un langage de gabarit, sans calcul. L'arrondi est demandé à OpenSearch dans la requête
(`format: "0.00"`), et le message lit la valeur déjà formatée : « 12.00 s ».
