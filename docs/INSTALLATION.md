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
cp .env.example .env     # remplacer les valeurs A_REMPLACER
./scripts/preflight.sh   # tout doit être [OK]
docker compose up -d
docker compose ps        # tous les services "healthy" au bout de ~2 minutes
```

Puis ouvrir http://localhost:5601 et se connecter avec `admin` et le mot de passe du `.env`.

## Problèmes fréquents

| Symptôme | Solution |
|---|---|
| `permission denied ... docker.sock` | Se déconnecter/reconnecter après `usermod -aG docker` |
| OpenSearch redémarre en boucle | `vm.max_map_count` trop bas, ou RAM insuffisante (`docker stats`) |
| `port is already allocated` | Changer `NGINX_PORT` dans `.env`, ou arrêter le programme qui utilise le port |
| Mot de passe admin refusé au démarrage | Il doit contenir majuscule, minuscule, chiffre et caractère spécial (8+ caractères) |
| Changement de mot de passe admin sans effet | Il n'est lu qu'au premier démarrage : `docker compose down -v` puis `up -d` |
