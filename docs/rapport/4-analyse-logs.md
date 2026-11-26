# 4. Analyse des logs collectés : pipeline, parsing et GeoIP

**Rédacteurs : CHETANGNI Kenneth, TOBOULA Christ (GeoIP, métriques)** · 2-3 pages

## 4.1 Le pipeline Fluent Bit

Un seul agent Fluent Bit (`fluent-bit/fluent-bit.yaml`) lit **quatre familles de sources**, les
normalise et les range dans **quatre familles d'index**, un index par jour.

```text
 ENTRÉES                         FILTRES                               SORTIES (TLS, fluentbit_writer)
 tail  access.json  ─nginx.*──▶  grep /health · geoip2 · nest ×2 ───▶  logs-nginx-AAAA.MM.JJ
 forward :24224     ─app.*────▶  parser JSON · grep /health · modify ─▶  logs-app-AAAA.MM.JJ
 tail  syslog/auth  ─system.*─▶  parser syslog (ISO puis BSD) ───────▶  logs-system-AAAA.MM.JJ
 systemd (option)   ─system.*─▶  record_modifier · modify ───────────▶  logs-system-AAAA.MM.JJ
 cpu · mem · disk · netif ─metrics.*─▶ lua (mem_p) ──────────────────▶  metrics-AAAA.MM.JJ
```

| Source | Entrée | Ce qu'on en tire | Volume du 25/11 |
|---|---|---|---|
| Journal d'accès Nginx | `tail` sur `access.json` (volume en lecture seule) | Chaque requête HTTP : IP, URI, statut, durée, User-Agent | 62 924 documents |
| Logs de l'API | `forward` : le démon Docker envoie la sortie standard du conteneur | Requête SQL décodée, échecs de connexion, durée SQL | 47 536 documents |
| Logs système de l'hôte | `tail` sur `/var/log/syslog` et `auth.log` (ou journal systemd) | Noyau, systemd, cron, connexions SSH | 4 580 documents |
| Métriques de l'hôte | `cpu`, `mem`, `disk`, `netif` toutes les 10 s | Méthode USE : utilisation CPU, RAM, disque, réseau | 11 719 mesures |

**Fiabilité.** Chaque entrée garde sa position de lecture dans une petite base (`db:`) et
tamponne sur disque (`storage.type: filesystem`) : un redémarrage de Fluent Bit ou une
indisponibilité d'OpenSearch ne fait perdre aucune ligne. Chaque sortie lit la réponse
d'OpenSearch dans un tampon de 4 Mo (`buffer_size`) : avec la valeur de 512 Ko utilisée
jusqu'au 26/11, les gros lots du déni de service étaient renvoyés à tort, donc indexés
plusieurs fois (§4.5). Nous n'utilisons
volontairement **pas** d'identifiant généré à partir du contenu : deux visites identiques dans
la même seconde (fréquent pendant un déni de service) seraient fusionnées en une seule.

## 4.2 Parsing : des champs typés plutôt que du texte

**Nginx** écrit son journal directement en JSON : le parser `nginx_json` n'a qu'à le lire et
à convertir la date (`time`) en `@timestamp`. Aucune expression régulière, donc aucune ligne
mal découpée, même quand l'URI contient des guillemets ou des espaces (charges d'injection).

**L'API** écrit aussi du JSON, mais Docker l'enveloppe dans un champ texte `log` : un filtre
`parser` le redéploie en champs (`route`, `query`, `status`, `duration_ms`, `event`…), en
conservant le nom et l'identifiant du conteneur. Les rares lignes non JSON (démarrage de
gunicorn) sont gardées telles quelles dans `message` : rien n'est jeté. Point fort pour la
sécurité, l'API journalise la requête **décodée** (`' OR 1=1--`) alors que Nginx la voit
encodée (`%27%20OR%201=1--`) : les deux index se complètent.

**Les logs système** n'ont pas de format unique : le parser essaie d'abord le format ISO récent,
puis le format BSD classique (`Nov 25 22:41:03 hôte programme[pid]: message`). Les machines
sans fichier syslog (Kali sans rsyslog, Fedora) lisent le journal systemd, dont seuls six
champs utiles sont gardés, renommés comme ceux des fichiers pour que les deux sources
s'interrogent de la même façon.

**Les types sont imposés par des templates d'index** (`templates/*.json`, chargés par `setup`
avant le premier log) : `status` en entier, `request_time` en nombre décimal, `client_ip` en
adresse IP, `client_geo.location` en point géographique, `uri` et `user_agent` en texte **avec
un sous-champ `keyword`** exact. Sans template, OpenSearch devinerait les types au premier
document, et une seule valeur mal formée suffirait à rendre une alerte muette.

**Le bruit est filtré à la source** : les sondes `/health` (une toutes les 10 s par conteneur)
ne sont pas des visites ; elles fausseraient le volume (INFRA-01) et la disponibilité.

## 4.3 Enrichissement GeoIP

Le filtre `geoip2` interroge la base **DB-IP City Lite** (licence CC BY 4.0, téléchargée par
`setup`, jamais versionnée) avec le champ `client_ip`, et ajoute le pays, son code ISO, la ville
et les coordonnées. Deux filtres `nest` regroupent ensuite ces clés sous l'objet
`client_geo` et le point `client_geo.location` attendu par les cartes.

| Indicateur (index Nginx du 25/11) | Valeur |
|---|---|
| Requêtes géolocalisées | **62 917 sur 62 924** (99,99 %) |
| Pays distincts | 10 |
| Attaquant principal (SEC-01, SEC-02) | 185.220.101.5, Allemagne |

**Pourquoi `client_ip` et pas l'adresse de connexion.** Dans Docker, toutes les requêtes
arrivent d'une adresse privée (172.x), que la GeoIP ne sait pas situer. Le scénario envoie donc
une IP publique dans `X-Forwarded-For`, et Nginx la recopie dans `client_ip` grâce à `real_ip`,
uniquement pour les requêtes venues des réseaux privés de Docker.

**Les 7 requêtes non géolocalisées** venaient d'adresses privées (tests manuels sans en-tête) :
pas de coordonnées. Le template déclare `ignore_malformed` sur `client_geo.location` : le log
est conservé, seul le point est ignoré.

## 4.4 Métriques de l'hôte

Les entrées `cpu`, `mem`, `disk` et `netif` alimentent `metrics-*` toutes les 10 secondes. Un
petit filtre Lua calcule `mem_p`, la RAM **réellement** utilisée, comme la commande `free` :
`(MemTotal − MemAvailable) / MemTotal`. La valeur brute de Fluent Bit (`Mem.used`) compte aussi
le cache disque, que Linux libère à la demande : elle affichait 97 % en permanence, contre
78 % réels mesurés par `free`. Un indicateur qui crie toujours « saturé » ne sert à rien.

## 4.5 Limites constatées

- **Perte de quelques logs avant correction.** Avant l'ajout de `ignore_malformed`, une requête
  venue d'une IP privée produisait un point géographique vide, et OpenSearch refusait le
  document entier. Une cinquantaine de lignes de tests manuels ont ainsi été perdues le 25/11 ;
  la correction s'applique à chaque nouvel index, donc dès le lendemain.
- **Champs texte et caractères spéciaux.** Le champ texte `uri` découpe `1=1` en deux mots : la
  recherche `*1=1*` ne trouvait rien. Les recherches et l'alerte SEC-01 interrogent donc le
  sous-champ exact `uri.keyword` pour ce motif (§6).
- **Doublons pendant le déni de service (corrigé le 26/11).** OpenSearch répond à chaque envoi
  groupé par une ligne d'environ 190 octets par document. Au-delà d'environ 2 700 documents par
  lot, cette réponse dépassait le tampon de lecture de Fluent Bit (`buffer_size: 512KB`) : Fluent
  Bit croyait à un échec et renvoyait un lot déjà indexé. Plus le débit est élevé, plus les lots
  sont gros : chez Jerry, 36 950 lignes Nginx ont donné 103 554 documents (×2,8) et un pic affiché
  de 82 000 requêtes par minute. Mesure de contrôle : 30 000 requêtes donnent 134 553 documents
  avec 512 Ko, et exactement 30 000 avec 4 Mo. Les volumes du 25/11 cités dans ce rapport ne sont
  pas touchés (62 924 documents pour 62 929 lignes) : le débit de ce soir-là ne remplissait pas
  les lots jusqu'à la limite.
- **Pas de contrôle de santé Docker pour Fluent Bit** : son image *distroless* ne contient ni
  shell ni `curl`. Sa santé se lit sur `http://127.0.0.1:2020/api/v1/health`.
- **Un seul nœud.** L'index n'a pas de réplique : une panne disque perd l'historique. C'est
  accepté pour un laboratoire, pas pour la production (§8).
