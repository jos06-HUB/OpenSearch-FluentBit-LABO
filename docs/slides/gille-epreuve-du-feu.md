# Slides de Gille-Christ : l'Épreuve du feu

**Créneau :** lancement du scénario à **06:30** (début de la Vue Exploitation), présentation de 10:00 à 18:00 avec Christ.
**Durée visée :** environ 3 minutes de présentation ; le reste du créneau, le scénario tourne et Christ
commente les alertes.
**Rappel :** les questions de M. ODJO sont individuelles. Chaque membre doit pouvoir expliquer
tout le projet, pas seulement sa partie.

---

## Slide 1 : Un incident en cinq temps

**Idée :** `scenario.sh` attaque notre propre infrastructure, une attaque par alerte du catalogue.

| Phase | Attaque | Volume | Alerte attendue |
|---|---|---|---|
| 1 | Déni de service réparti, 10 IP | 30 000 requêtes | INFRA-01 |
| 2 | Injection SQL (`OR 1=1`, `UNION SELECT`, `sqlmap`) | 15 requêtes | SEC-01 |
| 3 | Brute-force sur `/login`, une IP | 40 échecs | SEC-02 |
| 4 | Site lent : CPU de l'API limité à 5 % | 6 minutes | INFRA-03 |
| 5 | Panne : API arrêtée | 60 secondes | INFRA-02 |

**Le chiffre à retenir : 5 phases, 5 alertes, 0 cible externe.** Le script rend le CPU et redémarre l'API à la
fin, même après un Ctrl+C.

**À dire (40 secondes) :** « Chaque phase correspond à une alerte. Le site lent et la panne sont placés après le
DoS : sinon, les 30 000 requêtes noieraient les erreurs sous le seuil. »

---

## Slide 2 : La chronologie du 25 novembre

**Idée :** de l'attaque à la notification, en moins d'une minute pour les attaques rapides.

![Les cinq alertes reçues par e-mail](../captures/christ-mailpit-5-alertes-recadree.png)

| Heure | Événement | Délai |
|---|---|---|
| 22:53 | DoS lancé | |
| 22:54:35 | **INFRA-01** reçue (3 278 req/min) | < 1 min |
| 22:59:35 | **SEC-01** (13 injections) et **SEC-02** (40 échecs, 185.220.101.5) | 55 s et 23 s |
| 23:06:46 | **INFRA-03** reçue (p95 = 12 s) | passage suivant |
| 23:09:35 | **INFRA-02** reçue (62 % d'erreurs) | ~1 min |

**À dire (1 minute) :** « INFRA-03 et INFRA-02 sont évaluées sur cinq minutes : une lenteur ou quelques erreurs
doivent durer pour mériter une alerte. »

---

## Slide 3 : Ce que l'Épreuve nous a appris

**Idée :** chaque exécution a révélé quelque chose sur nos propres outils.

- **Le site n'a pas ralenti, il a saturé** : 815 requêtes sur 1 074 abandonnées au bout de 12 s. Le p95 mesuré
  (12 s) n'est qu'un plancher. L'alerte reste juste ; la phase se recalibre sur le PC de démonstration.
- **La panne donne des 502 et des 504**, selon que Nginx reçoit un refus immédiat ou attend son délai de 5 s.
- **Deux injections sur quinze échappaient à SEC-01** (`1=1` découpé en deux mots) : corrigé, 15 sur 15.
- **Ne jamais lancer `--no-latency` avec la panne** : sans le site lent, la panne tombe dans la fenêtre du DoS
  et ne représente plus que 1 % des requêtes.

**À dire (1 minute) :** « Le post-mortem fait partie de l'Épreuve : on ne se contente pas de dire que ça a marché,
on explique ce qui a surpris. »

---

## Fil de la démonstration

1. **15 minutes avant** : stack démarrée, `docker compose ps` tout `healthy`, Mailpit, Discord et les deux
   tableaux de bord ouverts, `alerting/scripts/test-webhook.sh` pour vérifier Discord.
2. **À 06:30**, au début de la partie de Jerry et sans l'interrompre, lancer `./scenario.sh --no-pause` **dans un vrai
   terminal**, depuis la racine du dépôt, **sans `--no-latency`**. Il faut environ 10 minutes jusqu'à INFRA-02.
3. Laisser parler les tableaux de bord (Jerry, Klervie) et les alertes (Christ) pendant que les phases défilent.
4. **Plan B** : si la démo échoue, lancer la vidéo de secours (`record-demo.sh`).

---

## Questions probables, avec réponses

**Les IP des attaquants sont-elles réelles ?** Ce sont de vraies IP publiques, mais simulées dans
`X-Forwarded-For` : elles servent à rendre la carte GeoIP significative. Aucune machine extérieure n'est contactée.

**Pourquoi 30 000 requêtes ?** C'est l'exigence de l'énoncé (30 000 lignes de log simulant un déni de service).

**Comment l'API retrouve-t-elle son CPU après le test ?** `docker update --cpus "$(nproc)"` : Docker ne sait pas
retirer une limite, on la remet au maximum. Le script le fait à la fin, même sur Ctrl+C.

**Pourquoi les 504 n'apparaissent-ils pas pendant le site lent ?** Le scénario abandonne ses requêtes à 12 s,
avant le délai de lecture de Nginx (15 s) : ce sont des 499 (client parti), pas des 5xx. INFRA-02 ne sonne donc pas.
