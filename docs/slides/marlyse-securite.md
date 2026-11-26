# Slides de Marlyse : sécurisation et durcissement

**Créneau :** 00:00 à 05:00 (contexte, architecture, sécurité), avec Précieux et Kenneth.
**Durée visée pour cette partie :** environ 1 minute 30.
**Rappel :** les questions de M. ODJO sont individuelles. Chaque membre doit pouvoir expliquer
tout le projet, pas seulement sa partie.

---

## Slide 1 : Aucun identifiant par défaut, tout est chiffré

**Idée :** la configuration de démonstration d'OpenSearch (certificats `demo`, compte `admin:admin`) est
exactement ce qu'une attaque cherche. Nous l'avons entièrement remplacée.

![admin:admin refusé](../captures/marlyse-admin-admin-refuse.png)

| Avant | Après |
|---|---|
| CA et certificats de démonstration | Notre CA (`scripts/gen-certs.sh`), clés jamais versionnées |
| `admin:admin`, comptes de démo | 5 comptes définis, mots de passe forts générés par `init.sh` |
| Dashboards en HTTP | HTTPS, certificat vérifié |
| Fluent Bit en `admin`, sans vérification TLS | `fluentbit_writer`, TLS vérifié |

**Le chiffre à retenir : `admin:admin` → 401.** Aucun compte par défaut ne survit au démarrage.

**À dire (30 secondes) :** « Tous les flux qui transportent des logs ou des identifiants sont chiffrés et
vérifiés par notre propre autorité de certification. Aucun mot de passe n'est dans Git. »

---

## Slide 2 : Le moindre privilège, compte par compte

**Idée :** chaque compte ne peut faire que son travail.

![analyst_soc : lecture autorisée, tout le reste refusé](../captures/marlyse-analyst-lecture-seule.png)

| Compte | Peut | Ne peut pas |
|---|---|---|
| `fluentbit_writer` | écrire dans `logs-*` et `metrics-*` | lire, supprimer (403) |
| `analyst_soc` | lire et chercher | écrire, supprimer, créer un objet (403) |
| `alerting_admin` | gérer moniteurs et canaux | le reste |
| `kibanaserver` | faire tourner Dashboards | — |

**Le chiffre à retenir : 7 appels testés avec `analyst_soc`** : la lecture répond 200, tout le reste 403.

**À dire (30 secondes) :** « Si le collecteur est compromis, l'attaquant peut écrire des logs, mais pas
effacer les preuves. Et l'analyste du SOC ne peut pas altérer ce qu'il analyse. »

---

## Slide 3 : Des conteneurs et des réseaux fermés

**Idée :** limiter ce qu'un conteneur compromis peut faire.

![Réseau backend interne, ports sur 127.0.0.1](../captures/marlyse-reseaux.png)

- `cap_drop: [ALL]` et `no-new-privileges` : aucun conteneur n'a les 40 capacités Docker par défaut.
- Réseau `backend` **interne** : l'API et PostgreSQL n'ont pas d'accès à Internet.
- **Tous les ports publiés** (site, Dashboards, OpenSearch, Mailpit) écoutent sur **127.0.0.1** uniquement.
- Versions d'images épinglées (jamais `latest`).

**À dire (30 secondes) :** « Même si l'API était compromise, elle ne pourrait ni télécharger un outil, ni
exfiltrer de données, ni atteindre la supervision. »

---

## Questions probables, avec réponses

**Pourquoi une CA maison et pas des certificats auto-signés par service ?** Une seule racine de confiance à
distribuer : Dashboards et Fluent Bit vérifient le même `root-ca.crt`.

**Où sont les mots de passe ?** Dans `.env`, ignoré par Git ; OpenSearch n'en garde que le hash bcrypt, calculé
au démarrage par `security-setup`. En production : un coffre (Vault) et une rotation.

**Le navigateur affiche « Non sécurisé ». Pourquoi ?** Notre CA n'est pas connue du navigateur ; il suffit
d'importer `certs/root-ca.crt`. En production, on utiliserait une CA d'entreprise.

**Que se passe-t-il si on modifie un rôle dans l'interface ?** `security-setup` recharge les fichiers YAML
versionnés : une modification non reportée dans le dépôt est perdue. C'est voulu, le dépôt fait foi.
