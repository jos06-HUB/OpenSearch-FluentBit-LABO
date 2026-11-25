# `opensearch/` + `certs/` — Sécurisation & Durcissement

**Responsable : BOUKARI Marlyse** · Secours : TOBOULA Christ
**Objectif :** zéro identifiant par défaut, TLS partout, comptes à moindre privilège, secrets hors de Git (Pilier 2).

## Procédure de démarrage (à respecter dans l'ordre)

```bash
cp .env.example .env
nano .env                    # remplacer TOUS les A_REMPLACER, dont les 4 comptes de service
./scripts/gen-certs.sh       # CA + certificats nœud / admin / dashboards dans certs/ (ignoré par Git)
./scripts/preflight.sh
docker compose up -d
docker compose ps           # security-setup doit être "exited (0)", tous les autres "healthy"
```

`security-setup` est un conteneur **one-shot** : il attend qu'OpenSearch réponde, hache les mots de passe
du `.env`, puis charge les utilisateurs/rôles avec `securityadmin.sh` signé par notre certificat admin.
Dashboards et Fluent Bit ne démarrent qu'après lui.

## Fichiers livrés

| Fichier | Rôle |
|---|---|
| `scripts/gen-certs.sh` | Génère la CA et 3 certificats (nœud, admin, dashboards). Idempotent, `--force` pour régénérer. |
| `opensearch/opensearch.yml` | TLS transport + HTTP, `allow_default_init_securityindex`, `authcz.admin_dn`, `nodes_dn`. |
| `opensearch/security/internal_users.yml` | 5 comptes, mots de passe hachés à partir du `.env` (jamais de hash en clair dans Git). |
| `opensearch/security/roles.yml` | `fluentbit_writer`, `analyst_soc`, `alerting_admin`. |
| `opensearch/security/roles_mapping.yml` | Mapping des comptes, admin conservé dans `all_access`, `kibanaserver` dans `kibana_server`. |
| `scripts/setup-security-container.sh` | Hachage + appel à `securityadmin.sh` (exécuté par le service `security-setup`). |
| `dashboards/opensearch_dashboards.yml` | HTTPS Dashboards, CA maison en `verificationMode: full`, compte `kibanaserver`. |
| `docker-compose.yml` | `no-new-privileges`, `cap_drop`, réseau `backend` interne, API 9200 sur `127.0.0.1`. |

## Comptes créés

| Utilisateur | Droits | Mot de passe dans `.env` |
|---|---|---|
| `admin` | Administration complète (`all_access`) — réservé au provisioning | `OPENSEARCH_INITIAL_ADMIN_PASSWORD` |
| `kibanaserver` | Compte de service interne de Dashboards (pas un login humain) | `KIBANASERVER_PASSWORD` |
| `fluentbit_writer` | Écriture dans `logs-*` et `metrics-*` uniquement, **aucune lecture ni suppression d'index** | `FLUENTBIT_OS_PASSWORD` |
| `analyst_soc` | Lecture seule des logs/métriques et des dashboards | `ANALYST_SOC_PASSWORD` |
| `alerting_admin` | Moniteurs, canaux de notification, lecture des logs | `ALERTING_ADMIN_PASSWORD` |

Les comptes de démo (`kibanaro`, `logstash`, `readall`, `snapshotrestore`…) ne sont pas chargés.

## Vérifications

```bash
set -a; . ./.env; set +a

# 1. admin:admin doit être refusé (401) ; -k ignore seulement notre CA maison
curl -k -s -o /dev/null -w '%{http_code}\n' -u admin:admin https://localhost:9200

# 2. Les certificats affichés doivent venir de notre CA (plus de -k nécessaire)
curl --cacert certs/root-ca.crt -u "admin:$OPENSEARCH_INITIAL_ADMIN_PASSWORD" \
  https://localhost:9200/_cluster/health?pretty
curl --cacert certs/root-ca.crt -u "admin:$OPENSEARCH_INITIAL_ADMIN_PASSWORD" \
  https://localhost:5601/api/status

# 3. Fluent Bit écrit avec son compte dédié et ne peut PAS supprimer un index (403 attendu)
curl --cacert certs/root-ca.crt -u "fluentbit_writer:$FLUENTBIT_OS_PASSWORD" \
  -XDELETE https://localhost:9200/logs-nginx-2000.01.01

# 4. Le SOC lit, mais n'écrit pas (403 attendu)
curl --cacert certs/root-ca.crt -u "analyst_soc:$ANALYST_SOC_PASSWORD" \
  -XDELETE https://localhost:9200/logs-nginx-2000.01.01

# 5. Aucun secret versionné
git check-ignore -v .env certs/root-ca.key certs/admin.key
```

Le navigateur doit afficher `CN=Groupe5 Root CA` comme émetteur du certificat sur https://localhost:5601.
Le certificat n'étant pas reconnu par les navigateurs, il faut l'accepter une fois (ou importer `certs/root-ca.crt`).

## Après une modification des fichiers de sécurité

Les fichiers YAML ne sont lus qu'au chargement dans l'index `.opendistro_security` :

```bash
docker compose run --rm security-setup        # réapplique les 3 fichiers
```

Pour repartir vraiment de zéro (nouveaux mots de passe, nouvelle CA) :

```bash
docker compose down -v
./scripts/gen-certs.sh --force
docker compose up -d
```

## État

- [x] J1 — `.env.example` et `.gitignore` revus : aucun secret, certificats et clés ignorés
- [x] J2 — `scripts/gen-certs.sh` : CA + certificats `opensearch`, `admin`, `dashboards`
- [x] J2 — `opensearch/opensearch.yml` : TLS transport + HTTP, `nodes_dn`, `authcz.admin_dn`
- [x] J2 — `internal_users.yml` (hash générés depuis le `.env`), `roles.yml`, `roles_mapping.yml`
- [x] J2 — HTTPS sur OpenSearch Dashboards + `verificationMode: full`
- [x] J5 — `no-new-privileges`, `cap_drop`, réseau `backend` interne, 9200/5601/8025/2020 sur `127.0.0.1`
- [x] J5 — Fluent Bit utilise `fluentbit_writer` et vérifie la CA maison
- [x] J3 — `fluentbit_writer` peut aussi écrire dans `metrics-*` (métriques CPU/RAM/disque/réseau de Fluent Bit)
- [x] Validation locale — `security-setup` applique les 3 fichiers ; `admin:admin` → 401, suppressions par `fluentbit_writer`/`analyst_soc` → 403
- [x] Rapport — [Guide de durcissement](../docs/rapport/3-guide-durcissement.md) (tableau avant/après, validation et 6 captures générées)

## Attention

- Les images sont épinglées sur des versions exactes (`3.9.0`, `5.1.5`, …) : jamais de `:latest`.
- `OPENSEARCH_INITIAL_ADMIN_PASSWORD` ne sert plus à l'installation démo (désactivée) : il est lu par `security-setup` pour hacher le compte `admin`.
- Si les clés ne sont pas lisibles par l'UID 1000 : `sudo chown -R 1000:1000 certs/`.
- Les DN de `opensearch.yml` sont au format Java attendu par `securityadmin.sh` (`C=BJ,L=...,CN=admin`), pas au format OpenSSL.
