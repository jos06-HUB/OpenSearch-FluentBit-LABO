# Slides de Kenneth : infrastructure cible et collecte

**Créneaux :** 00:00 à 05:00 (infrastructure cible) puis 05:00 à 10:00 (pipeline de collecte), avec Précieux,
Marlyse, Jerry et Klervie.
**Durée visée :** environ 1 minute pour la cible, 1 minute 30 pour la collecte.
**Rappel :** les questions de M. ODJO sont individuelles. Chaque membre doit pouvoir expliquer
tout le projet, pas seulement sa partie.

---

## Slide 1 : Une cible réaliste, qui produit de vrais logs

**Idée :** une boutique en ligne minimale, mais complète : un proxy, une API, une base.

- **Nginx** : sert le site et relaie `/products` et `/login`. Son journal est écrit **directement en JSON**.
- **API Flask** (gunicorn, utilisateur non-root) : `/health`, `/products?search=`, `/login`. Requêtes SQL
  **paramétrées** : l'injection est journalisée, mais sans effet sur la base.
- **PostgreSQL 17** : tables `users` et `products`, mots de passe hachés en bcrypt.

**Le chiffre à retenir : 0 ligne SQL injectée exécutée**, alors que les 15 injections sont toutes visibles dans les logs.

**À dire (1 minute) :** « La cible est vulnérable en apparence, pas en réalité : c'est ce qui nous permet de
rejouer l'attaque autant de fois que nécessaire. »

---

## Slide 2 : Du log brut au champ typé

**Idée :** un log utile est un log découpé en champs, pas une ligne de texte.

```text
tail access.json ─▶ grep /health · geoip2 · nest ─▶ logs-nginx-AAAA.MM.JJ
forward :24224   ─▶ parser JSON · grep /health  ─▶ logs-app-AAAA.MM.JJ
syslog / journal ─▶ parser ISO puis BSD          ─▶ logs-system-AAAA.MM.JJ
cpu · mem · disk ─▶ lua (RAM réelle, mem_p)      ─▶ metrics-AAAA.MM.JJ
```

- **4 sources, 4 index par jour**, un seul agent Fluent Bit (21 Mo de RAM).
- **Templates d'index** chargés avant le premier log : `status` en entier, `client_ip` en adresse IP,
  `client_geo.location` en point géographique. Sans eux, une seule valeur mal formée rendrait une alerte muette.
- L'API journalise la requête **décodée** (`' OR 1=1--`), Nginx la voit **encodée** : les deux index se complètent.

**Le chiffre à retenir : 62 917 requêtes géolocalisées sur 62 924** pendant l'Épreuve du feu (99,99 %).

**À dire (45 secondes) :** « Fluent Bit lit, découpe, géolocalise, puis envoie en TLS avec un compte qui ne
peut qu'écrire. Rien n'est perdu si OpenSearch redémarre : la position de lecture et un tampon sont sur disque. »

---

## Slide 3 : Un défaut trouvé, mesuré, corrigé

**Idée :** pendant le DoS, Fluent Bit indexait certaines requêtes plusieurs fois.

| `buffer_size` | Requêtes envoyées | Documents indexés |
|---|---|---|
| 512 Ko (avant) | 30 000 | 134 553 |
| **4 Mo (après)** | 30 000 | **30 000** |

La réponse d'OpenSearch à un gros lot dépassait le tampon de lecture : Fluent Bit croyait à un échec et
renvoyait un lot déjà indexé. Plus le débit est élevé, plus les lots sont gros.

**À dire (45 secondes) :** « Jerry a vu un pic impossible sur le tableau de bord. On a mesuré, reproduit,
corrigé, puis vérifié sur une installation neuve : 30 357 documents pour 30 357 lignes. »

---

## Questions probables, avec réponses

**Pourquoi Nginx écrit-il en JSON ?** Pour éviter les expressions régulières : une URI contenant des guillemets
(une charge d'injection) ne casse pas le découpage.

**Comment la GeoIP situe-t-elle des requêtes qui viennent de Docker ?** Les conteneurs ont des adresses privées.
Le scénario envoie une IP publique dans `X-Forwarded-For`, que Nginx retient (`real_ip`) uniquement pour les
réseaux privés de Docker ; la GeoIP lit ensuite `client_ip`.

**Pourquoi la RAM affichait-elle 97 % au début ?** `Mem.used` compte le cache disque. Un filtre Lua calcule
maintenant `mem_p` = (MemTotal − MemAvailable) / MemTotal, comme la commande `free`.

**Pourquoi ne pas utiliser `generate_id` contre les doublons ?** Il fusionnerait deux visites identiques dans la
même seconde, très fréquentes pendant un DoS : on perdrait des requêtes réelles.
