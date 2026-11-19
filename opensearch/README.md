# `opensearch/` + `certs/` — Sécurisation & Durcissement

**Responsable : BOUKARI Marlyse** · Secours : TOBOULA Christ
**Objectif :** zéro identifiant par défaut, TLS partout, comptes à moindre privilège, secrets hors de Git (Pilier 2 — 3 pts).

## État actuel
OpenSearch démarre avec le plugin Security et un mot de passe admin fort lu depuis `.env`,
mais avec les **certificats de démonstration** et les **comptes de démo** (`kibanaserver`, `kibanaro`, `logstash`…) : c'est ce qu'il faut remplacer.

## À livrer
- [ ] **J1** — Relire `.env.example` et `.gitignore` (aucun secret ne doit pouvoir être versionné)
- [ ] **J2** — `scripts/gen-certs.sh` (OpenSSL) : CA racine + certificats `opensearch` (nœud), `admin`, `dashboards` → générés dans `certs/` (non versionné)
- [ ] **J2** — `opensearch/opensearch.yml` : TLS transport + HTTP avec nos certificats, `plugins.security.allow_default_init_securityindex`, `nodes_dn`, `authcz.admin_dn`
- [ ] **J2** — `opensearch/security/internal_users.yml` (mots de passe **hachés**), `roles.yml`, `roles_mapping.yml` :
  - `fluentbit_writer` : écriture uniquement sur `logs-*`
  - `analyst_soc` : lecture seule logs + dashboards
  - `alerting_admin` : gestion des moniteurs
  - `kibanaserver` avec un vrai mot de passe ; suppression des comptes de démo
- [ ] **J2** — HTTPS sur OpenSearch Dashboards (`dashboards/opensearch_dashboards.yml`, en lien avec Jerry)
- [ ] **J5** — Durcissement des conteneurs : `no-new-privileges`, `read_only` quand possible, `cap_drop`, utilisateurs non-root, images épinglées
- [ ] **J5** — Vérifier le cloisonnement réseau (`backend` interne, 9200 lié à `127.0.0.1`)
- [ ] Rapport : **Guide de durcissement** (tableau avant/après + captures : `admin:admin` refusé, certificat, rôles)

## Terminé quand
- `curl -k -u admin:admin https://localhost:9200` → **401**
- Le navigateur affiche le certificat de **notre** CA sur https://localhost:5601
- Fluent Bit écrit avec `fluentbit_writer` et ne peut **pas** supprimer un index
- `git grep -i password` ne renvoie aucune valeur réelle

## Attention
- Les fichiers de sécurité ne sont chargés qu'à l'initialisation : après modification, `securityadmin.sh` ou `docker compose down -v`.
- Hacher un mot de passe : `docker compose exec opensearch /usr/share/opensearch/plugins/opensearch-security/tools/hash.sh -p 'MotDePasse'`
