# 8. Bilan critique et recommandations professionnelles

**Rédaction : toute l'équipe, coordonnée par ZANNOU Précieux** · 1-2 pages

## 8.1 Ce qui fonctionne

| Objectif | Résultat mesuré |
|---|---|
| Déploiement reproductible | Installation vierge en **3 min 53**, en 3 commandes, sans aucune intervention ; tout est rechargé depuis le dépôt à chaque démarrage |
| Sécurité | TLS vérifié partout où passent logs et identifiants, aucun compte par défaut, 5 comptes aux droits minimaux, aucun secret dans Git |
| Collecte | 4 sources, 4 familles d'index, champs typés ; **99,99 %** des requêtes géolocalisées |
| Détection | **5 alertes sur 5** pendant l'Épreuve du feu, en moins d'une minute pour les attaques rapides, **une seule notification** par alerte et par canal |
| Sobriété | 2,8 Gio de RAM pour toute la plateforme, dont 21 Mo pour Fluent Bit |

## 8.2 Ce qui nous a résisté (et ce que nous en avons appris)

- **Les tests trouvent ce que la relecture ne voit pas.** Le plus utile de nos bugs n'était
  visible qu'en conditions réelles : bash remplace la variable `LINES` par la hauteur du
  terminal, si bien que le déni de service n'envoyait que 24 requêtes lancé à la main, alors
  qu'il fonctionnait dans nos tests automatisés. Leçon : tester dans les conditions exactes
  de la démonstration.
- **Comparer ce qui est émis et ce qui est indexé.** Un pic de 82 000 requêtes par minute pour
  30 000 envoyées a révélé que Fluent Bit indexait plusieurs fois les gros lots du déni de
  service (tampon de lecture trop petit, §4.5). Aucune alerte ne l'aurait signalé : c'est la
  comparaison du fichier de logs et de l'index, faite par Jerry, qui l'a montré. Une chaîne de
  supervision doit elle-même être supervisée.
- **Un indicateur juste vaut mieux qu'un indicateur spectaculaire.** La RAM affichée à 97 %
  (cache compris) donnait l'image d'une machine saturée ; la vraie valeur était 78 %. Nous
  avons recalculé l'indicateur à la source, comme la commande `free`.
- **Le texte intégral a ses pièges.** Un champ texte découpe `1=1` en deux mots : notre alerte
  SQLi a manqué 2 injections sur 15 avant que nous passions par le sous-champ exact
  `uri.keyword`. L'alerte avait sonné quand même, mais un attaquant prudent serait passé.
- **Simuler une panne n'est pas simuler une lenteur.** Sur une machine chargée, limiter le CPU
  de l'API à 5 % a provoqué une saturation (815 requêtes abandonnées) plutôt qu'un simple
  ralentissement : le p95 mesuré (12 s) n'était plus que le délai d'abandon du client.
- **Docker et la géolocalisation.** Dans Docker, toutes les requêtes viennent d'une adresse
  privée. Il a fallu faire porter l'IP publique par `X-Forwarded-For`, la faire reprendre par
  Nginx (`real_ip`) en ne faisant confiance qu'aux réseaux internes, et rendre l'index tolérant
  aux adresses non géolocalisables pour ne plus perdre de logs.
- **OpenSearch n'a pas de clause `for:`** (persistance d'une condition, comme dans Prometheus).
  Nous l'avons reconstruite avec la fenêtre de la requête, la fréquence du moniteur et le
  throttling, et nous en avons mesuré l'effet (§6.5).

## 8.3 Limites assumées du laboratoire

- **Un seul nœud OpenSearch**, sans réplique : une panne disque perd l'historique.
- **Aucune politique de rétention** : un index par jour, conservé indéfiniment.
- **L'attaquant et la supervision partagent la même machine** : une attaque lourde ralentit
  aussi OpenSearch.
- **Certificats auto-signés** et **mots de passe dans un fichier `.env`** (hors Git, mais sur
  le disque).
- **IP sources simulées** par `X-Forwarded-For` : la carte illustre la chaîne GeoIP, pas une
  vraie clientèle.

## 8.4 Recommandations pour un passage en production

1. **Haute disponibilité** : trois nœuds OpenSearch (gestionnaires et données), une réplique
   par index, des instantanés (*snapshots*) quotidiens vers un stockage externe.
2. **Cycle de vie des index (ISM)** : index « chaud » 7 jours, puis lecture seule et
   compression, suppression à 90 jours (ou selon l'obligation légale de conservation).
3. **Secrets** : coffre-fort (HashiCorp Vault, secrets Docker ou Kubernetes) et rotation des
   mots de passe et certificats ; certificats d'une autorité d'entreprise.
4. **Collecte séparée** : un agent Fluent Bit par serveur, qui envoie vers un tampon (Kafka)
   ou directement en TLS mutuel, pour que la supervision survive à la machine supervisée.
5. **Réaction automatique** : relier SEC-01 et SEC-02 à un blocage (liste noire Nginx,
   `fail2ban`, règle WAF) et ajouter une alerte « service indisponible » plus rapide que la
   détection par les 5xx.
6. **Détection comportementale** : activer le plugin *Anomaly Detection* d'OpenSearch sur le
   volume et la latence, pour compléter des seuils fixes qui ne s'adaptent pas aux heures
   creuses et aux pics de saison.
7. **Superviser la supervision** : suivre les métriques internes de Fluent Bit (envois en échec,
   nouvelles tentatives, sur le port 2020) et comparer chaque jour le volume émis au volume
   indexé, pour détecter une perte ou des doublons.
8. **Gouvernance** : revue trimestrielle des seuils à partir des faux positifs observés, et
   procédure d'incident (§6.4) testée régulièrement, comme nous l'avons fait avec `scenario.sh`.

## 8.5 Retour d'expérience de l'équipe

Synthèse, rôle par rôle, de ce qui a marché, de la principale difficulté rencontrée et de la
recommandation que chacun retient pour un vrai SOC.

| Rôle | Ce qui a marché | Difficulté rencontrée | Recommandation |
|---|---|---|---|
| Déploiement (Précieux) | Trois commandes, aucun clic : `setup` recharge tout depuis Git | Garder Git comme seule vérité à sept, avec des Pull Requests relues | Tester sur une machine vierge dès le début, pas à la fin |
| Sécurité (Marlyse) | CA maison, cinq comptes au moindre privilège, 0 identifiant par défaut | Formats exigés par `securityadmin.sh` (DN Java, permissions de tenant) | Un coffre-fort et une rotation pour les secrets |
| Collecte (Kenneth, Christ) | Champs typés par templates, 99,99 % des requêtes géolocalisées | IP privées de Docker pour la GeoIP ; doublons pendant le DoS | Comparer chaque jour le volume émis et le volume indexé |
| Tableaux de bord (Jerry, Klervie) | Seuils alignés sur les alertes, exports NDJSON rechargés | Index pattern sans liste de champs, RAM fausse (cache compté) | Vérifier chaque chiffre affiché contre sa source |
| Alertes (Christ) | 5 alertes sur 5, une seule notification chacune | Pas de `for:`, Mustache sans calcul, `1=1` découpé en deux mots | Relier SEC-01 et SEC-02 à un blocage automatique |
| Scénario (Gille-Christ) | Cinq phases réversibles, même après Ctrl+C | `LINES` remplacée par bash, saturation au lieu d'un ralentissement | Répéter dans les conditions exactes de la démonstration |
| Infrastructure cible (Kenneth) | Requêtes SQL paramétrées : l'injection est vue mais sans effet | Développer sous Windows pour une stack Linux (WSL2) | Une même image de poste pour toute l'équipe |
