# Installation de l'environnement (à faire par chaque membre — J1)

## Linux (Debian, Ubuntu, Kali)

```bash
sudo apt update
sudo apt install -y docker.io docker-compose-plugin git
# si "docker-compose-plugin" est introuvable : sudo apt install -y docker-compose-v2
sudo usermod -aG docker $USER        # puis se déconnecter / se reconnecter
docker run --rm hello-world          # doit afficher "Hello from Docker!"
docker compose version               # doit afficher une version 2.x
```

Réglage **obligatoire** pour OpenSearch (sinon il s'arrête au démarrage) :

```bash
sudo sysctl -w vm.max_map_count=262144
echo 'vm.max_map_count=262144' | sudo tee /etc/sysctl.d/99-opensearch.conf
```

## Windows

1. Installer **Docker Desktop** (backend WSL2) et **Git for Windows**.
2. Dans PowerShell : `wsl -d docker-desktop sysctl -w vm.max_map_count=262144` (à refaire après chaque redémarrage).
3. Lancer les commandes du projet depuis **Git Bash** ou un terminal WSL.

## Vérification

Dans le dossier du projet :

```bash
./scripts/init.sh           # .env (mots de passe forts aléatoires), certificats, vérification : tout [OK]
docker compose up -d        # 1re fois : 2 à 5 min (téléchargements), Internet nécessaire
docker compose ps           # tout est "healthy", sauf security-setup et setup : "exited (0)"
docker compose logs setup   # bilan du provisioning : tout doit être [OK]
```

`init.sh` fait, dans l'ordre : `cp .env.example .env` en remplaçant chaque `A_REMPLACER` par un
mot de passe fort, puis `./scripts/gen-certs.sh` et `./scripts/preflight.sh`. Il n'écrase jamais
un `.env` existant : pour choisir ses propres mots de passe, créer `.env` à la main **avant** de
le lancer. Les mots de passe se lisent dans `.env` (par exemple `OPENSEARCH_INITIAL_ADMIN_PASSWORD`
pour le compte `admin`).

**Rien d'autre à faire à la main :** le service `setup` (`scripts/setup.sh`) s'exécute après OpenSearch
et Dashboards, et **avant** Fluent Bit. Il télécharge la base GeoIP DB-IP City Lite (non versionnée ;
mois courant, puis les deux précédents si besoin), charge les 4 index templates, importe les tableaux
de bord et les recherches, puis crée les canaux et les 5 alertes. Il est relancé à chaque
`docker compose up -d` (idempotent) ; pour le relancer seul : `docker compose run --rm setup`.

> ⚠️ Le code fait foi : `setup` **écrase** les tableaux de bord de même identifiant.
> Exporter ses modifications en NDJSON (`dashboards/saved_objects/`) **avant** de relancer la stack.

Puis ouvrir **https**://localhost:5601 (accepter le certificat de notre CA une fois) et se connecter avec
`admin` et le mot de passe du `.env`, ou avec `analyst_soc` pour une session en lecture seule.

## Problèmes fréquents

| Symptôme | Solution |
|---|---|
| `permission denied ... docker.sock` | Se déconnecter/reconnecter après `usermod -aG docker` |
| OpenSearch redémarre en boucle | `vm.max_map_count` trop bas, ou RAM insuffisante (`docker stats`) |
| `setup` en `exited (1)` : Fluent Bit ne démarre pas | Lire `docker compose logs setup` : base GeoIP non téléchargée (Internet ?) ou template refusé ; corriger puis `docker compose up -d` |
| `setup` : `Permission denied` sur la base GeoIP | Mettre `HOST_UID` / `HOST_GID` dans `.env` (`id -u`, `id -g`) |
| `port is already allocated` | Changer `NGINX_PORT` dans `.env`, ou arrêter le programme qui utilise le port |
| Mot de passe admin refusé au démarrage | Il doit contenir majuscule, minuscule, chiffre et caractère spécial (8+ caractères) |
| Changement d'un mot de passe de service sans effet | Relancer `docker compose run --rm security-setup` pour recharger les hash |
| `curl: (60) SSL certificate problem` | Utiliser `--cacert certs/root-ca.crt`, ou importer ce fichier dans le navigateur |
| Plus d'alerte Discord après un changement de réseau (Wi-Fi, partage de connexion) | OpenSearch garde l'ancien serveur DNS : `docker compose restart opensearch`. À vérifier avant la démo avec `alerting/scripts/test-webhook.sh` |
| `security-setup` en `exited (1)` | Vérifier que les 5 mots de passe sont renseignés dans `.env` et que `certs/` contient les certificats |
