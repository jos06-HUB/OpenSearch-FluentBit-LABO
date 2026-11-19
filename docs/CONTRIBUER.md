# Règles de travail sur le dépôt

Chacun travaille **dans son dossier local** (son clone du dépôt) et n'envoie sur GitHub que du travail **propre et testé**.
`main` contient toujours une version qui démarre.

## 1. Une seule fois : récupérer le projet

```bash
git clone https://github.com/jos06-HUB/OpenSearch-FluentBit-LABO.git
cd OpenSearch-FluentBit-LABO
cp .env.example .env        # puis remplacer les valeurs A_REMPLACER
./scripts/preflight.sh
docker compose up -d
```

## 2. À chaque tâche

```bash
git switch main && git pull                  # partir de la dernière version
git switch -c prenom/sujet                   # ex. kenneth/fluent-bit-nginx, christ/mailpit
# ... travailler, tester avec docker compose up -d ...
git add <fichiers>
git commit -m "fluent-bit: collecte des logs nginx"
git push -u origin prenom/sujet
```

Puis sur GitHub : **Pull Request** vers `main`. Le chef d'équipe relit et fusionne.

## 3. Règles

1. **Jamais de mot de passe, clé, token ou URL de webhook dans Git.** Uniquement dans `.env` (ignoré par Git).
   Si une nouvelle variable est nécessaire, l'ajouter dans `.env.example` avec une valeur factice.
2. **Tester avant de pousser** : `docker compose up -d` puis `docker compose ps` (tout doit être `healthy`).
3. **Ne modifier que son dossier.** Pour toucher au `docker-compose.yml` ou au dossier d'un autre, prévenir son responsable.
4. **Petits commits clairs**, préfixés par le dossier : `alerting: …`, `dashboards: …`, `targets: …`.
5. **Brouillons** : les garder dans un dossier `brouillon/` (ignoré par Git), pas dans le dépôt.
6. **Une tâche finie** : la cocher dans le `README.md` de son dossier et l'annoncer au point du soir.
7. **Un blocage** : le signaler tout de suite sur le groupe, au chef d'équipe et à son binôme de secours.

## 4. Commandes utiles

| Commande | Effet |
|---|---|
| `docker compose ps` | État des services |
| `docker compose logs -f <service>` | Suivre les logs d'un service |
| `docker compose restart <service>` | Redémarrer après une modification de config |
| `docker compose down` | Tout arrêter (les données sont conservées) |
| `docker compose down -v` | Tout arrêter **et effacer les données** |
| `docker stats` | Consommation mémoire/CPU |
