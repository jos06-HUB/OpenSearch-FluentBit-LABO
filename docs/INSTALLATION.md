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
cp .env.example .env        # remplacer TOUTES les valeurs A_REMPLACER, dont les 4 comptes de service
./scripts/gen-certs.sh      # CA + certificats nœud/admin/dashboards dans certs/ (non versionné)
./fluent-bit/christ/geoip/download-geoip.sh  # base DB-IP City Lite (non versionnée)
./scripts/preflight.sh      # tout doit être [OK]
docker compose up -d
docker compose ps           # tout est "healthy", sauf security-setup qui doit être "exited (0)"
```

Puis ouvrir **https**://localhost:5601 (accepter le certificat de notre CA une fois) et se connecter avec
`admin` et le mot de passe du `.env`, ou avec `analyst_soc` pour une session en lecture seule.

## Problèmes fréquents

| Symptôme | Solution |
|---|---|
| `permission denied ... docker.sock` | Se déconnecter/reconnecter après `usermod -aG docker` |
| OpenSearch redémarre en boucle | `vm.max_map_count` trop bas, ou RAM insuffisante (`docker stats`) |
| `port is already allocated` | Changer `NGINX_PORT` dans `.env`, ou arrêter le programme qui utilise le port |
| Mot de passe admin refusé au démarrage | Il doit contenir majuscule, minuscule, chiffre et caractère spécial (8+ caractères) |
| Changement d'un mot de passe de service sans effet | Relancer `docker compose run --rm security-setup` pour recharger les hash |
| `curl: (60) SSL certificate problem` | Utiliser `--cacert certs/root-ca.crt`, ou importer ce fichier dans le navigateur |
| `security-setup` en `exited (1)` | Vérifier que les 5 mots de passe sont renseignés dans `.env` et que `certs/` contient les certificats |
