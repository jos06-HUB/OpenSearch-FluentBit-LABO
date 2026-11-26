# 3. Guide de durcissement (Pilier 2)

**Rédactrice : BOUKARI Marlyse** · 3 pages · captures déposées dans `docs/captures/marlyse-*.png`.

## 1. Pourquoi durcir

La configuration de démarrage d'OpenSearch est une configuration de **démonstration** : certificats connus de tous (`demo`, `kirk`), comptes connus (`admin:admin`, `kibanaro`, `logstash`), API REST parfois exposée sur toutes les interfaces. Dans un lab de sécurité, ces valeurs sont précisément ce qu'une attaque cherche. Le durcissement appliqué ici vise quatre objectifs : chiffrement, authentification forte, moindre privilège et cloisonnement réseau.

## 2. Tableau avant / après

| Élément | Avant | Après |
|---|---|---|
| CA | CA de démonstration fournie par l'image | CA locale générée par `scripts/gen-certs.sh` (`CN=Groupe5 Root CA`) |
| Certificat nœud / HTTP | `esnode.pem` de démo | `certs/opensearch.crt`, SAN `opensearch`, `localhost`, `127.0.0.1` |
| Certificat administrateur | `kirk.pem` de démo | `certs/admin.crt`, DN déclaré dans `authcz.admin_dn` |
| Comptes de démo | `kibanaro`, `logstash`, `readall`, `snapshotrestore` | Supprimés : 5 comptes uniquement, tous définis explicitement |
| Mot de passe admin | Valeur initiale connue | Hash bcrypt généré depuis `.env` au démarrage |
| Dashboards | HTTP, `verificationMode: none` | HTTPS avec notre CA, `verificationMode: full`, compte `kibanaserver` dédié |
| Fluent Bit | Compte `admin` (tous droits), `tls.verify: off` | `fluentbit_writer` (écriture seule sur `logs-*`), `tls.verify: on` + CA |
| Utilisateur SOC | Inexistant | `analyst_soc` en lecture seule |
| Alerting | Compte admin partagé | `alerting_admin` (moniteurs + canaux uniquement) |
| Conteneurs | Droits Docker par défaut | `no-new-privileges`, `cap_drop: [ALL]` (sauf capacités nécessaires) |
| Réseau | Tous les services sur un même réseau | `dmz` / `backend` (interne) / `monitoring` cloisonnés |
| Port 9200 | Lié à l'hôte | Lié à `127.0.0.1` uniquement |
| Images | Tags flous possibles | Versions exactes épinglées |

## 3. Procédure reproductible

1. `cp .env.example .env` puis remplacer les 7 valeurs `A_REMPLACER` (dont les 4 nouveaux comptes de service).
2. `./scripts/gen-certs.sh` : génère la CA (10 ans) puis 3 certificats (825 jours) signés par celle-ci. Les clés sont en `600` et `certs/` est ignoré par Git.
3. `./scripts/preflight.sh` : vérifie Docker, `vm.max_map_count`, RAM, ports et secrets.
4. `docker compose up -d` : `opensearch` démarre avec notre `opensearch.yml` ; le script de démo est désactivé (`DISABLE_INSTALL_DEMO_CONFIG=true`).
5. Le service `security-setup` hache les mots de passe avec `hash.sh`, puis appelle `securityadmin.sh -f ... -t internalusers|roles|rolesmapping` avec le certificat admin.
6. `dashboards` et `fluent-bit` attendent la fin de `security-setup` (`service_completed_successfully`) avant de démarrer.

## 4. Justification des choix

- **CA maison plutôt que certificats auto-signés par service** : une seule racine de confiance à distribuer ; Dashboards et Fluent Bit vérifient exactement le même `root-ca.crt`.
- **`fluentbit_writer` en écriture seule** : le collecteur n'a aucun besoin de lire ni de supprimer un index. Si un pipeline est compromis, l'impact est limité aux index `logs-*`.
- **`analyst_soc` en lecture seule** : l'analyse forensique ne doit pas pouvoir altérer les preuves.
- **`alerting_admin` séparé** : la création de moniteurs ne doit pas nécessiter le compte `admin`.
- **`cap_drop: [ALL]`** : aucun conteneur n'a besoin des 40 capacités Docker par défaut ; `IPC_LOCK` est conservé pour OpenSearch (`bootstrap.memory_lock`) et `NET_BIND_SERVICE`, `CHOWN`, `SETUID`, `SETGID` pour Nginx (port 80, préparation des répertoires temporaires et bascule vers l'utilisateur `nginx`).
- **Réseau `backend: internal: true`** : l'API et PostgreSQL n'ont pas d'accès Internet direct, même si l'API est compromise.

## 5. Captures réalisées

Captures générées sous forme de rendus de sorties CLI, reproductibles sans navigateur.

| Capture | Commande / action | Résultat observé |
|---|---|---|
| [marlyse-admin-admin-refuse.png](../captures/marlyse-admin-admin-refuse.png) | `curl -k -i -u admin:admin https://localhost:9200` | `401 Unauthorized` (`-k` uniquement pour ignorer le certificat maison) |
| [marlyse-certificat-ca.png](../captures/marlyse-certificat-ca.png) | `openssl s_client -connect localhost:5601 -CAfile certs/root-ca.crt` | Émetteur `CN=Groupe5 Root CA`, `Verify return code: 0 (ok)` |
| [marlyse-roles.png](../captures/marlyse-roles.png) | API Security `/roles/fluentbit_writer` | Actions d'écriture sur `logs-*` et `metrics-*` (métriques USE) uniquement, ni lecture ni suppression |
| [marlyse-users.png](../captures/marlyse-users.png) | API Security `/internalusers` | 5 comptes, aucun compte de démo (hashes non affichés) |
| [marlyse-fluentbit-delete-refuse.png](../captures/marlyse-fluentbit-delete-refuse.png) | `curl -XDELETE` avec `fluentbit_writer` sur un index | `403 Forbidden` |
| [marlyse-analyst-lecture-seule.png](../captures/marlyse-analyst-lecture-seule.png) | 7 appels avec `analyst_soc` (API OpenSearch et Dashboards) | Lecture et recherche `200` ; écriture, suppression, comptes de sécurité et création d'objet Dashboards `403` |
| [marlyse-reseaux.png](../captures/marlyse-reseaux.png) | `docker compose ps` + `docker network inspect g5-opensearch_backend` | `Internal: true`, API/DB sans port public, 9200 sur `127.0.0.1` |

## 6. Limites connues et recommandations

- Le certificat étant auto-signé, il doit être importé manuellement dans le navigateur ; en production, utiliser une CA d'entreprise ou Let's Encrypt.
- Les mots de passe restent dans `.env` (fichier ignoré) : en production, utiliser un coffre (Vault, Secrets Docker/Kubernetes).
- Les clés sont générées sur la machine de déploiement : les stocker dans un coffre et prévoir une rotation (`--force` puis redémarrage complet).
- `securityadmin.sh` écrase les fichiers chargés : toute modification via l'API doit être reportée dans les YAML versionnés, sinon elle sera perdue au prochain `docker compose run --rm security-setup`.
- Le durcissement des images elles-mêmes (distroless, scan CVE) reste à faire ; les versions sont au moins épinglées.

## 7. Validation locale (24/11/2026, complétée le 26/11)

- `docker compose up -d --build` puis `security-setup` : `internalusers`, `roles` et `rolesmapping` chargés avec succès.
- `/_cluster/health` retourne `green` ; `/api/status` de Dashboards retourne `200` avec `kibanaserver`.
- `admin:admin` retourne `401` ; `fluentbit_writer` et `analyst_soc` retournent `403` sur une suppression d'index.
- Fluent Bit a écrit dans `logs-nginx-2026.11.24` avec `fluentbit_writer` ; `analyst_soc` lit les logs (`200`) mais `fluentbit_writer` ne peut pas les lire (`403`).
- Le certificat de Dashboards est vérifié avec succès par notre CA (`Verify return code: 0`).
- `.env` et `certs/*.key` sont ignorés par Git ; les hashes des comptes sont générés au démarrage et non versionnés.
- 26/11 : `analyst_soc` vérifié aussi côté Dashboards (lecture d'un tableau de bord `200`, création d'objet `403`) ; installation complète sur une machine vierge avec des mots de passe générés par `scripts/init.sh` : aucun compte par défaut, `security-setup` et `setup` terminés sans erreur.
- Correctifs appliqués pendant la validation : DN au format Java attendu par `securityadmin.sh`, `tenant_permissions` retiré des blocs `index_permissions`, capacités minimales `CHOWN`/`SETUID`/`SETGID` ajoutées à Nginx.
