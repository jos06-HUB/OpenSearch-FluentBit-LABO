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

## Windows (via WSL2 + Ubuntu — recommandé)

On travaille dans **Ubuntu sous WSL2** : c'est un vrai Linux intégré à Windows, toutes les commandes du projet
(`preflight.sh`, `scenario.sh`…) y fonctionnent à l'identique. Éviter PowerShell et Git Bash pour le projet.

**1. Installer WSL2 + Ubuntu** — PowerShell **en administrateur** :
```powershell
wsl --install -d Ubuntu
```
Redémarrer le PC, ouvrir **Ubuntu** depuis le menu Démarrer, choisir un nom d'utilisateur et un mot de passe Linux.

**2. Installer Docker Desktop** (https://www.docker.com/products/docker-desktop/), puis dans ses réglages :
- *General* → **Use the WSL 2 based engine** coché
- *Resources → WSL integration* → activer **Ubuntu** → *Apply & restart*
- *Resources* : laisser au moins **4 Go** de mémoire à Docker

**3. Réglage obligatoire pour OpenSearch** — créer le fichier `C:\Users\<ton-nom>\.wslconfig` (Bloc-notes) contenant :
```ini
[wsl2]
kernelCommandLine = "sysctl.vm.max_map_count=262144"
```
Puis dans PowerShell : `wsl --shutdown`, et relancer Docker Desktop.

**4. Dans le terminal Ubuntu** :
```bash
sudo apt update && sudo apt install -y git gh
docker run --rm hello-world                  # Docker Desktop doit être lancé
sysctl vm.max_map_count                      # doit afficher 262144
git config --global user.name "Prénom NOM"
git config --global user.email "ton-email-github"
gh auth login                                # GitHub.com → HTTPS → navigateur
gh auth setup-git
```

**5. Cloner le projet dans le dossier Linux** (pas dans `/mnt/c/...` : lent et source d'erreurs de droits) :
```bash
cd ~ && git clone https://github.com/jos06-HUB/OpenSearch-FluentBit-LABO.git && cd OpenSearch-FluentBit-LABO
```
Pour modifier les fichiers : `code .` (VS Code + extension **WSL**). Les interfaces s'ouvrent dans le navigateur Windows
(http://localhost:5601, http://localhost:8025…).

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
| `permission denied ... docker.sock` | Linux : se déconnecter/reconnecter après `usermod -aG docker`. Windows : activer l'intégration WSL d'Ubuntu dans Docker Desktop |
| `docker: command not found` dans Ubuntu (Windows) | Docker Desktop n'est pas lancé, ou l'intégration WSL d'Ubuntu n'est pas activée |
| `/bin/bash^M: bad interpreter` | Fichier converti en fins de ligne Windows : `sed -i 's/\r$//' <fichier>` (le `.gitattributes` du dépôt évite ce problème) |
| OpenSearch redémarre en boucle | `vm.max_map_count` trop bas, ou RAM insuffisante (`docker stats`) |
| `port is already allocated` | Changer `NGINX_PORT` dans `.env`, ou arrêter le programme qui utilise le port |
| Mot de passe admin refusé au démarrage | Il doit contenir majuscule, minuscule, chiffre et caractère spécial (8+ caractères) |
| Changement de mot de passe admin sans effet | Il n'est lu qu'au premier démarrage : `docker compose down -v` puis `up -d` |
